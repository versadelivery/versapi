module DeliveryPersonAuthenticatable
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_delivery_person!
  end

  def current_delivery_person
    @current_delivery_person
  end

  def authenticate_delivery_person!
    user = User.authenticate_with_token(token)

    if user.nil?
      return render json: { error: "Não autorizado" }, status: :unauthorized
    end

    unless user.delivery_man? || user.shop_memberships.delivery_man.exists?
      return render json: { error: "Acesso restrito a entregadores" }, status: :forbidden
    end

    linked_shops = user.accessible_shops.to_a
    active_shop = linked_shops.find { |shop| shop.approved? && !shop.blocked? }

    unless active_shop
      fallback_shop = linked_shops.first || user.shop
      payload = fallback_shop ? fallback_shop.access_denied_json : { error: "Sua loja ainda não foi aprovada ou foi desativada.", code: "SHOP_UNAUTHORIZED", blocked: false }
      return render json: payload, status: :forbidden
    end

    @current_delivery_person = user
  end

  def token
    request.headers["Authorization"]&.split(" ")&.last
  end
end
