class BaseStorage
  def store(id, bytes)
    raise NotImplementedError, "#{self.class.name} must implement store"
  end

  def retrieve(id)
    raise NotImplementedError, "#{self.class.name} must implement retrieve"
  end
end
