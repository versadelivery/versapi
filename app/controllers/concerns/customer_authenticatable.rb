module CustomerAuthenticatable
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_request!
  end

  def current_customer
    @current_customer
  end

  def authenticate_request!
    @current_customer = Customer.authenticate_with_token(token)
    render json: { error: "Não autorizado" }, status: :unauthorized unless @current_customer
  end

  def token
    request.headers["Authorization"]&.split(" ")&.last
  end
end
