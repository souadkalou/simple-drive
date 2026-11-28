require "test_helper"
require "tmpdir"

class BlobsApiTest < ActionDispatch::IntegrationTest
  TOKEN = "test-token"
  ENV_KEYS = %w[API_TOKEN STORAGE_BACKEND LOCAL_STORAGE_PATH]

  setup do
    @saved_env = ENV.to_h.slice(*ENV_KEYS)
    @storage_dir = Dir.mktmpdir
    ENV["API_TOKEN"] = TOKEN
    ENV["STORAGE_BACKEND"] = "local"
    ENV["LOCAL_STORAGE_PATH"] = @storage_dir
  end

  teardown do
    FileUtils.rm_rf(@storage_dir)
    ENV_KEYS.each { |key| ENV[key] = @saved_env[key] }
  end

  def auth_headers
    { "Authorization" => "Bearer #{TOKEN}" }
  end

  def post_blob(id, data)
    post "/v1/blobs", params: { id: id, data: data }, headers: auth_headers, as: :json
  end

  test "rejects requests without a token" do
    get "/v1/blobs/anything"
    assert_response :unauthorized
  end

  test "rejects requests with a wrong token" do
    get "/v1/blobs/anything", headers: { "Authorization" => "Bearer wrong" }
    assert_response :unauthorized
  end

  test "stores and retrieves a blob" do
    post_blob("hello", "SGVsbG8gU2ltcGxlIFN0b3JhZ2UgV29ybGQh")
    assert_response :created

    get "/v1/blobs/hello", headers: auth_headers
    assert_response :ok
    body = response.parsed_body
    assert_equal "hello", body["id"]
    assert_equal "SGVsbG8gU2ltcGxlIFN0b3JhZ2UgV29ybGQh", body["data"]
    assert_equal "27", body["size"]
    assert_match(/\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z\z/, body["created_at"])
  end

  test "supports ids with slashes and dots" do
    post_blob("photos/cat.png", "bWVvdw==")
    get "/v1/blobs/photos/cat.png", headers: auth_headers
    assert_response :ok
    assert_equal "photos/cat.png", response.parsed_body["id"]
  end

  test "rejects data that is not valid Base64" do
    post_blob("bad", "not base64!")
    assert_response :unprocessable_content
  end

  test "rejects a request with missing data" do
    post "/v1/blobs", params: { id: "x" }, headers: auth_headers, as: :json
    assert_response :bad_request
  end

  test "rejects a duplicate id" do
    post_blob("dup", "SGk=")
    post_blob("dup", "SGk=")
    assert_response :conflict
  end

  test "returns 404 for an unknown id" do
    get "/v1/blobs/missing", headers: auth_headers
    assert_response :not_found
  end
end
