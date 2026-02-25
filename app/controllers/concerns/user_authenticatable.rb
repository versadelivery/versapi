module UserAuthenticatable
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_request!
  end

  def current_user
    @current_user
  end

  def current_shop
    @current_shop ||= current_user.shop
  end

  def authenticate_request!
    @current_user = User.authenticate_with_token(token)
    
    if @current_user.nil?
      return render json: { error: "Não autorizado" }, status: :unauthorized
    end

    if !current_shop.approved?
      return render json: { 
        error: "Sua loja ainda não foi aprovada ou foi desativada.", 
        code: "SHOP_UNAUTHORIZED" 
      }, status: :forbidden
    end
  end

  def token
    request.headers["Authorization"]&.split(" ")&.last
  end

  def authenticate_if_present!
    return unless token.present?
    @current_user = User.authenticate_with_token(token)
  end
end
