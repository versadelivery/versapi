module SuperAdminAuthenticatable
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_super_admin!
  end

  def current_super_admin
    @current_super_admin
  end

  def authenticate_super_admin!
    @current_super_admin = SuperAdmin.authenticate_with_token(token)

    return if @current_super_admin.present?

    render json: { error: "Não autorizado" }, status: :unauthorized
  end

  def token
    request.headers["Authorization"]&.split(" ")&.last
  end
end
