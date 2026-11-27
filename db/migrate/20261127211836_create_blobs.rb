class CreateBlobs < ActiveRecord::Migration[8.1]
  def change
    create_table :blobs do |t|
      t.string :blob_id
      t.integer :size
      t.string :storage_backend

      t.timestamps
    end
    add_index :blobs, :blob_id, unique: true
  end
end
