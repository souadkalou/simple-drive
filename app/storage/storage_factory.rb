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
    else
      raise ArgumentError, "Unknown storage backend: #{name}"
    end
  end
end