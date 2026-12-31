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

  def current_group
    @current_group ||= current_user&.group
  end

  def current_shop
    @current_shop
  end

  def current_membership
    return @current_membership if defined?(@current_membership)

    @current_membership = current_user&.membership_for(current_shop)
  end

  def authenticate_request!
    @current_user = User.authenticate_with_token(token)

    if @current_user.nil?
      return render json: { error: "Não autorizado" }, status: :unauthorized
    end

    return unless resolve_current_shop!

    if !impersonation_token? && (!current_shop.approved? || current_shop.blocked?)
      render json: current_shop.access_denied_json, status: :forbidden
    end
  end

  def token
    request.headers["Authorization"]&.split(" ")&.last
  end

  def authenticate_if_present!
    return unless token.present?

    @current_user = User.authenticate_with_token(token)
    return if @current_user.nil?

    return unless resolve_current_shop!

    # Equipe de loja bloqueada não lê nem lança pedido pelas rotas que aceitam token opcional
    if current_shop.blocked? && !impersonation_token?
      render json: current_shop.access_denied_json, status: :forbidden
    end
  end

  private

  def resolve_current_shop!
    raw_shop_id = requested_shop_id

    if raw_shop_id.present?
      parsed_id = parse_shop_id(raw_shop_id)
      shop = parsed_id ? Shop.find_by(id: parsed_id) : nil

      if shop.nil? || !current_user.can_access_shop?(shop)
        render json: {
          error: "Você não tem acesso a esta loja.",
          code: "SHOP_ACCESS_DENIED"
        }, status: :forbidden
        return false
      end

      @current_shop = shop
    else
      @current_shop = current_user.default_accessible_shop
      if @current_shop.nil?
        render json: {
          error: "Você não tem acesso a esta loja.",
          code: "SHOP_ACCESS_DENIED"
        }, status: :forbidden
        return false
      end
    end

    true
  end

  def requested_shop_id
    header_id = request.headers["X-Shop-Id"].presence
    return header_id if header_id.present?

    params[:shop_id].presence if controller_path == "print_jobs"
  end

  def parse_shop_id(value)
    Integer(value.to_s.strip, 10)
  rescue ArgumentError, TypeError
    nil
  end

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
