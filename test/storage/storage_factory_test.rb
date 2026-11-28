require "test_helper"

class StorageFactoryTest < ActiveSupport::TestCase
  test "builds the right class for each backend name" do
    assert_instance_of LocalStorage, StorageFactory.build("local")
    assert_instance_of DatabaseStorage, StorageFactory.build("database")
  end

  test "rejects an unknown backend name" do
    assert_raises(ArgumentError) { StorageFactory.build("banana") }
  end
end
