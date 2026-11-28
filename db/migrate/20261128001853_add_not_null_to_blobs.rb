class AddNotNullToBlobs < ActiveRecord::Migration[8.1]
  def change
    change_column_null :blobs, :blob_id, false
    change_column_null :blobs, :size, false
    change_column_null :blobs, :storage_backend, false
  end
end
