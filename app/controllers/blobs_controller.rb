class BlobsController < ApplicationController
  def create
    id   = params[:id].to_s
    data = params[:data].to_s

    if id.blank? || data.blank?
      return render json: { error: "id and data are required" }, status: :bad_request
    end

    begin
      bytes = Base64.strict_decode64(data)
    rescue ArgumentError
      return render json: { error: "data is not valid Base64" }, status: :unprocessable_content
    end

    if Blob.exists?(blob_id: id)
      return render json: { error: "a blob with this id already exists" }, status: :conflict
    end

    storage.store(id, bytes)
    blob = Blob.create!(blob_id: id, size: bytes.bytesize, storage_backend: "local")

    render json: {
      id: blob.blob_id,
      size: blob.size.to_s,
      created_at: blob.created_at.utc.iso8601
    }, status: :created
  end

  private

  def storage
    LocalStorage.new(ENV.fetch("LOCAL_STORAGE_PATH", Rails.root.join("tmp", "blobs").to_s))
  end
end