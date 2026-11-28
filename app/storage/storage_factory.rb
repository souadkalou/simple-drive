class StorageFactory
  def self.current_name
    ENV.fetch("STORAGE_BACKEND", "local")
  end

  def self.build(name)
    case name
    when "local"
      LocalStorage.new(ENV.fetch("LOCAL_STORAGE_PATH", Rails.root.join("tmp", "blobs").to_s))
    when "database"
      DatabaseStorage.new
    when "s3"
      S3Storage.new(
        endpoint:   ENV.fetch("S3_ENDPOINT"),
        bucket:     ENV.fetch("S3_BUCKET"),
        access_key: ENV.fetch("S3_ACCESS_KEY"),
        secret_key: ENV.fetch("S3_SECRET_KEY"),
        region:     ENV.fetch("S3_REGION", "us-east-1")
      )
    when "ftp"
      FtpStorage.new(
        host:      ENV.fetch("FTP_HOST"),
        port:      ENV.fetch("FTP_PORT", "21"),
        username:  ENV.fetch("FTP_USERNAME"),
        password:  ENV.fetch("FTP_PASSWORD"),
        directory: ENV.fetch("FTP_DIRECTORY", "/")
      )
    else
      raise ArgumentError, "Unknown storage backend: #{name}"
    end
  end
end
