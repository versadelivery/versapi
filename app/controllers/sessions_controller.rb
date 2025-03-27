class SessionsController < ApplicationController
  skip_before_action :authenticate_request!, only: [ :login ]

  def login
    result = Users::Organizers::Login.call(params: params)

    if result.success?
      render json: UserSerializer.new(result.user).serializable_hash.merge(token: result.token), status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end
end
