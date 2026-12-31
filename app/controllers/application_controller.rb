class ApplicationController < ActionController::API
  include UserAuthenticatable

  rescue_from ActiveSupport::MessageVerifier::InvalidSignature do
    render json: { error: ValidatesImage::INVALID_UPLOAD }, status: :unprocessable_entity
  end
end
