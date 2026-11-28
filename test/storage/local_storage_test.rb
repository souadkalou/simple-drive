require "test_helper"
require "tmpdir"

class LocalStorageTest < ActiveSupport::TestCase
  setup do
    @dir = Dir.mktmpdir
    @storage = LocalStorage.new(@dir)
  end

  teardown { FileUtils.rm_rf(@dir) }

  test "stores and retrieves binary data" do
    bytes = "\x00\xFFbinary".b
    @storage.store("some/id.txt", bytes)
    assert_equal bytes, @storage.retrieve("some/id.txt")
  end

  test "never writes outside its folder, even for tricky ids" do
    @storage.store("../../escape", "x")
    assert_equal 1, Dir.children(@dir).size
  end
end
