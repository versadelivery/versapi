module UserAuthenticatable
  extend ActiveSupport::Concern

  include PermissionAuthorizable

  included do
    before_action :authenticate_request!
    before_action :authorize_permission!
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

    if !current_shop.approved? && !impersonation_token?
      render json: current_shop.access_denied_json, status: :forbidden
    end
  end

  def token
    request.headers["Authorization"]&.split(" ")&.last
  end

  def authenticate_if_present!
    return unless token.present?
    @current_user = User.authenticate_with_token(token)
    # Equipe de loja bloqueada não lê nem lança pedido pelas rotas que aceitam token opcional
    render json: current_shop.access_denied_json, status: :forbidden if @current_user && current_shop.blocked? && !impersonation_token?
  end

  private

  def impersonation_token?
    token_payload&.dig("impersonated_by_super_admin_id").present?
  end

  def token_payload
    return @token_payload if defined?(@token_payload)
    return nil unless token.present?

    @token_payload = begin
      result = Auth::Jwt::DecodeToken.call(token: token)
      result.success? ? result.decoded_token.first : nil
    end
  end
end
