class DatabaseStorage < BaseStorage
  def store(id, bytes)
    BlobContent.create!(blob_id: id, data: bytes)
  end

  def retrieve(id)
    BlobContent.find_by!(blob_id: id).data
  end
end
