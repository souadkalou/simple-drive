require "net/ftp"
require "digest"
require "stringio"

class FtpStorage < BaseStorage
  def initialize(host:, port:, username:, password:, directory: "/")
    @host      = host
    @port      = port.to_i
    @username  = username
    @password  = password
    @directory = directory
  end

  def store(id, bytes)
    connect do |ftp|
      ftp.storbinary("STOR #{file_name(id)}", StringIO.new(bytes), Net::FTP::DEFAULT_BLOCKSIZE)
    end
  end

  def retrieve(id)
    connect do |ftp|
      data = String.new(encoding: Encoding::BINARY)
      ftp.retrbinary("RETR #{file_name(id)}", Net::FTP::DEFAULT_BLOCKSIZE) { |chunk| data << chunk }
      data
    end
  end

  private

  def file_name(id)
    Digest::SHA256.hexdigest(id)
  end

  def connect
    Net::FTP.open(@host, port: @port, username: @username, password: @password, passive: true) do |ftp|
      ftp.binary = true
      ftp.chdir(@directory)
      yield ftp
    end
  end
end
