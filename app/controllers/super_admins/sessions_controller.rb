module SuperAdmins
  class SessionsController < BaseController
    skip_before_action :authenticate_super_admin!, only: [ :login ]

    def login
      result = SuperAdmins::Organizers::Login.call(params: params)

      if result.success?
        render json: SuperAdminSerializer.new(result.super_admin).serializable_hash.merge(token: result.token), status: :ok
      else
        render json: { error: result.error }, status: :unprocessable_entity
      end
    end
  end
end
