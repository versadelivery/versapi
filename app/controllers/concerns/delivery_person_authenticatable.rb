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

    unless user.delivery_man?
      return render json: { error: "Acesso restrito a entregadores" }, status: :forbidden
    end

    unless user.shop.approved?
      return render json: {
        error: "Sua loja ainda não foi aprovada ou foi desativada.",
        code: "SHOP_UNAUTHORIZED"
      }, status: :forbidden
    end

    @current_delivery_person = user
  end

  def token
    request.headers["Authorization"]&.split(" ")&.last
  end
end
