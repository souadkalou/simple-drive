# Simple Drive

A Ruby on Rails API for storing and retrieving blobs (any binary data) by id,
with a single interface over multiple storage backends:

- **Local file system**
- **Database table** (separate from the metadata table)
- **Amazon S3–compatible storage**, implemented with a plain HTTP client and a
  hand-written AWS Signature Version 4 signer (no S3 SDK)
- **FTP server** (bonus)

Every request is authenticated with a Bearer token.

## Requirements

- Ruby 3.4, Rails 8.1
- SQLite (default Rails database, no setup needed)

## Setup

```bash
bundle install
cp .env.example .env      # then edit the values
bin/rails db:prepare
bin/rails server
```

The API runs on `http://localhost:3000`.

## Configuration

Settings are read from environment variables. In development they are loaded
from `.env` (see `.env.example`); `.env` is git-ignored.

| Variable | Required | Description |
|---|---|---|
| `API_TOKEN` | yes | Bearer token clients must send. If unset, every request is rejected. Generate one with `openssl rand -hex 32`. |
| `STORAGE_BACKEND` | no | `local` (default), `database`, `s3` or `ftp` |
| `LOCAL_STORAGE_PATH` | for `local` | Directory for stored files (default `tmp/blobs`) |
| `S3_ENDPOINT` | for `s3` | e.g. `http://localhost:7070` or `https://s3.amazonaws.com` |
| `S3_BUCKET` | for `s3` | Bucket name |
| `S3_ACCESS_KEY` / `S3_SECRET_KEY` | for `s3` | Credentials |
| `S3_REGION` | no | Default `us-east-1` |
| `FTP_HOST` | for `ftp` | FTP server host |
| `FTP_PORT` | no | Default `21` |
| `FTP_USERNAME` / `FTP_PASSWORD` | for `ftp` | FTP login |
| `FTP_DIRECTORY` | no | Directory on the FTP server, default `/` |

## API

All requests need the header `Authorization: Bearer <API_TOKEN>`.

### Store a blob — `POST /v1/blobs`

```bash
curl -X POST http://localhost:3000/v1/blobs \
  -H "Authorization: Bearer $API_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"id": "any_valid_string_or_identifier", "data": "SGVsbG8gU2ltcGxlIFN0b3JhZ2UgV29ybGQh"}'
```

`201 Created`:
```json
{ "id": "any_valid_string_or_identifier", "size": "27", "created_at": "2026-11-28T00:00:00Z" }
```

### Retrieve a blob — `GET /v1/blobs/<id>`

Ids may contain slashes and dots, e.g. `GET /v1/blobs/photos/cat.png`.

```bash
curl http://localhost:3000/v1/blobs/any_valid_string_or_identifier \
  -H "Authorization: Bearer $API_TOKEN"
```

`200 OK`:
```json
{
  "id": "any_valid_string_or_identifier",
  "data": "SGVsbG8gU2ltcGxlIFN0b3JhZ2UgV29ybGQh",
  "size": "27",
  "created_at": "2026-11-28T00:00:00Z"
}
```

`size` is the size in bytes of the decoded data; `created_at` is UTC (ISO 8601).

### Errors

| Status | When |
|---|---|
| `400 Bad Request` | `id` or `data` is missing |
| `401 Unauthorized` | Missing or wrong Bearer token |
| `404 Not Found` | No blob with this id |
| `409 Conflict` | A blob with this id already exists |
| `422 Unprocessable Content` | `data` is not valid Base64 (strict decoding) |

## Storage backends

### Local file system
`STORAGE_BACKEND=local`. Files are written to `LOCAL_STORAGE_PATH`. Each file is
named with the SHA-256 hash of the blob id, so ids containing `/`, `..` or other
special characters can never create sub-folders or escape the storage directory.

### Database
`STORAGE_BACKEND=database`. Bytes are stored in the `blob_contents` table, which
is separate from the `blobs` metadata table.

### S3-compatible storage
`STORAGE_BACKEND=s3`. Works with any S3-compatible service (AWS S3, MinIO,
DigitalOcean Spaces, Versity S3 Gateway, …). Only the endpoint and keys change.

No S3 library is used. `app/storage/s3_storage.rb` talks to S3 with Ruby's
`net/http` and signs every request with **AWS Signature Version 4**, implemented
with `openssl` and `digest`:

1. Build the canonical request (method, path, signed headers, SHA-256 of the body).
2. Build the string to sign (algorithm, timestamp, scope, hash of the canonical request).
3. Derive a signing key from the secret with HMAC-SHA256 (date → region → `s3` → `aws4_request`).
4. Sign, and send the result in the `Authorization` header. The secret never leaves the app.

Objects use path-style URLs (`/<bucket>/<key>`) and the key is the SHA-256 of the
blob id, so no URL-encoding of user input is needed.

**Running a local S3 server for development** (Versity S3 Gateway):

```bash
wget https://github.com/versity/versitygw/releases/download/v1.8.0/versitygw_1.8.0_linux_amd64.deb
sudo apt install -y ./versitygw_1.8.0_linux_amd64.deb
mkdir -p ~/s3data
ROOT_ACCESS_KEY="simpledrive" ROOT_SECRET_KEY="simpledrive-secret" versitygw --port :7070 posix ~/s3data

# create the bucket (in another terminal)
curl --aws-sigv4 "aws:amz:us-east-1:s3" --user "simpledrive:simpledrive-secret" \
  -X PUT http://localhost:7070/simple-drive
```

### FTP (bonus)
`STORAGE_BACKEND=ftp`. Uses Ruby's `net-ftp` library in passive, binary mode.
Each file is named with the SHA-256 hash of the blob id.

**Running a local FTP server for development:**

```bash
sudo apt install -y python3-pyftpdlib
mkdir -p ~/ftpdata
python3 -m pyftpdlib -p 2121 -w -u simpledrive -P ftp-secret -d ~/ftpdata
```

## Tests

```bash
bin/rails test
```

- `test/integration/blobs_api_test.rb` — end-to-end API tests: authentication,
  store/retrieve, ids with slashes, invalid Base64, missing fields, duplicates, 404.
- `test/storage/` — unit tests for each storage class and the factory.

The S3 and FTP tests need a running server, so they are skipped by default:

```bash
S3_TEST=1 bin/rails test test/storage/s3_storage_test.rb
FTP_TEST=1 bin/rails test test/storage/ftp_storage_test.rb
```

## Design

```
BlobsController ──> StorageFactory ──> BaseStorage (store / retrieve)
                                         ├── LocalStorage
                                         ├── DatabaseStorage
                                         ├── S3Storage
                                         └── FtpStorage
```

- **Strategy pattern:** each backend is a class implementing the same interface
  (`BaseStorage#store(id, bytes)` and `#retrieve(id)`). The controller only talks
  to that interface and never knows which backend it is using.
- **Factory:** `StorageFactory` is the only place that knows the list of
  backends and how to configure them. Adding a backend means one new class and
  one new branch in the factory. The controller does not change.
- **Metadata vs data:** the `blobs` table stores only metadata (`blob_id`,
  `size`, `storage_backend`, timestamps). The bytes live in the chosen backend.
- **Each blob remembers its backend:** `GET` reads from the backend recorded on
  the blob, so blobs stored before the setting changed remain readable.
- **Bytes are stored before metadata is saved**, so a failed upload never
  leaves a metadata row pointing at missing data.
- **Authentication** is a `before_action` in `ApplicationController`, so every
  endpoint is protected by default. Tokens are compared with a constant-time
  comparison to avoid timing attacks.
- **Database constraints** (`null: false`, unique index on `blob_id`) enforce the
  rules at the database level as well as in code.

## Possible improvements

- Return a clear `502`/`503` when a storage backend is unreachable (currently `500`).
- Handle two simultaneous uploads with the same id as `409` (the unique index
  already prevents duplicate metadata).
- Stream large files instead of holding them in memory.
- Support virtual-hosted–style S3 URLs.
- FTPS (encrypted FTP) support.