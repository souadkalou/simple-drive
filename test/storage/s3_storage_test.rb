require "test_helper"

class S3StorageTest < ActiveSupport::TestCase
  test "stores and retrieves data through a real S3-compatible server" do
    skip "Set S3_TEST=1 and run an S3-compatible server to enable" unless ENV["S3_TEST"] == "1"

    storage = StorageFactory.build("s3")
    id = "s3-test-#{SecureRandom.hex(4)}"
    bytes = "Hello from the S3 test".b

    storage.store(id, bytes)
    assert_equal bytes, storage.retrieve(id).b
  end
end
