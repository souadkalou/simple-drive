require "digest"
require "fileutils"

class LocalStorage < BaseStorage
    def initialize(root_path)
    @root_path = root_path
    FileUtils.mkdir_p(@root_path)
  end

  def store(id, bytes)
    File.binwrite(path_for(id), bytes)
  end

  def retrieve(id)
    File.binread(path_for(id))
  end

  private

  def path_for(id)
    File.join(@root_path, Digest::SHA256.hexdigest(id))
  end
end
