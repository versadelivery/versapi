module JwtAuthenticatable
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_request!
  end

  def current_user
    @current_user
  end

  def current_shop
    @current_shop ||= @current_user.shop
  end

  private

  def authenticate_request!
    @current_user = User.authenticate_with_token(token)
    render json: { error: "Não autorizado" }, status: :unauthorized unless @current_user
  end


  def token
    request.headers["Authorization"]&.split(" ")&.last
  end
end
