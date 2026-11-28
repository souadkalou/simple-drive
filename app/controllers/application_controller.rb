class ApplicationController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods

  before_action :authenticate

  private

  def authenticate
    authenticated = authenticate_with_http_token do |token, _options|
      expected = ENV["API_TOKEN"]
      expected.present? && ActiveSupport::SecurityUtils.secure_compare(token, expected)
    end

    unless authenticated
      render json: { error: "unauthorized" }, status: :unauthorized
    end
  end
end
