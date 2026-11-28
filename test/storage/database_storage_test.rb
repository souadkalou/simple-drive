require "test_helper"

class DatabaseStorageTest < ActiveSupport::TestCase
  test "stores and retrieves binary data in its own table" do
    bytes = "\x00\x01binary".b
    DatabaseStorage.new.store("db-1", bytes)

    assert_equal bytes, DatabaseStorage.new.retrieve("db-1")
    assert_equal 0, Blob.count
  end
end
