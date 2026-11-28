require "net/http"
require "openssl"
require "digest"

class S3Storage < BaseStorage
  def initialize(endpoint:, bucket:, access_key:, secret_key:, region: "us-east-1")
    @endpoint   = URI(endpoint)
    @bucket     = bucket
    @access_key = access_key
    @secret_key = secret_key
    @region     = region
  end

  def store(id, bytes)
    response = send_request("PUT", object_path(id), bytes)
    raise "S3 upload failed: #{response.code} #{response.body}" unless response.is_a?(Net::HTTPSuccess)
  end

  def retrieve(id)
    response = send_request("GET", object_path(id), "")
    raise "S3 download failed: #{response.code} #{response.body}" unless response.is_a?(Net::HTTPSuccess)
    response.body
  end

  private

  # Path-style URL: /bucket/key. The key is the SHA-256 of the id, like in
  # LocalStorage, so ids with slashes or special characters never need URL-encoding.
  def object_path(id)
    "/#{@bucket}/#{Digest::SHA256.hexdigest(id)}"
  end

  def send_request(method, path, body)
    now          = Time.now.utc
    amz_date     = now.strftime("%Y%m%dT%H%M%SZ")
    date         = now.strftime("%Y%m%d")
    payload_hash = Digest::SHA256.hexdigest(body)
    host         = host_header

    # 1. Canonical request
    signed_headers    = "host;x-amz-content-sha256;x-amz-date"
    canonical_headers = "host:#{host}\nx-amz-content-sha256:#{payload_hash}\nx-amz-date:#{amz_date}\n"
    canonical_request = [ method, path, "", canonical_headers, signed_headers, payload_hash ].join("\n")

    # 2. String to sign
    scope          = "#{date}/#{@region}/s3/aws4_request"
    string_to_sign = [ "AWS4-HMAC-SHA256", amz_date, scope, Digest::SHA256.hexdigest(canonical_request) ].join("\n")

    # 3 + 4. Signing key and signature
    signature = OpenSSL::HMAC.hexdigest("SHA256", signing_key(date), string_to_sign)

    # 5. Build and send the HTTP request
    request = method == "PUT" ? Net::HTTP::Put.new(path) : Net::HTTP::Get.new(path)
    request["Host"]                 = host
    request["x-amz-date"]           = amz_date
    request["x-amz-content-sha256"] = payload_hash
    request["Authorization"]        = "AWS4-HMAC-SHA256 Credential=#{@access_key}/#{scope}, " \
                                      "SignedHeaders=#{signed_headers}, Signature=#{signature}"
    if method == "PUT"
      request["Content-Type"] = "application/octet-stream"
      request.body = body
    end

    Net::HTTP.start(@endpoint.host, @endpoint.port, use_ssl: @endpoint.scheme == "https") do |http|
      http.request(request)
    end
  end

  def signing_key(date)
    k_date    = hmac("AWS4#{@secret_key}", date)
    k_region  = hmac(k_date, @region)
    k_service = hmac(k_region, "s3")
    hmac(k_service, "aws4_request")
  end

  def hmac(key, data)
    OpenSSL::HMAC.digest("SHA256", key, data)
  end

  def host_header
    default_port = @endpoint.scheme == "https" ? 443 : 80
    @endpoint.port == default_port ? @endpoint.host : "#{@endpoint.host}:#{@endpoint.port}"
  end
end
