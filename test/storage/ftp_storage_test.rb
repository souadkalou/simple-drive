require "test_helper"

class FtpStorageTest < ActiveSupport::TestCase
  test "stores and retrieves data through a real FTP server" do
    skip "Set FTP_TEST=1 and run an FTP server to enable" unless ENV["FTP_TEST"] == "1"

    storage = StorageFactory.build("ftp")
    id = "ftp-test-#{SecureRandom.hex(4)}"
    bytes = "\x00\x01Hello from the FTP test".b

    storage.store(id, bytes)
    assert_equal bytes, storage.retrieve(id)
  end
end
