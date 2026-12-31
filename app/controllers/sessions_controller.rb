class SessionsController < ApplicationController
  skip_before_action :authenticate_request!, only: [ :login ]

  def login
    result = Users::Organizers::Login.call(params: params)

    if result.success?
      active_shop = result.user.default_accessible_shop
      render json: UserSerializer.new(result.user, params: { active_shop: active_shop }).serializable_hash.merge(token: result.token), status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def me
    render json: UserSerializer.new(current_user, params: { active_shop: current_shop }).serializable_hash, status: :ok
  end
end
