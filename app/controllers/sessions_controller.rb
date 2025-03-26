class SessionsController < ApplicationController
  def login
    result = Users::Organizers::Login.call(params: params)

    if result.success?
      render json: ShopUserSerializer.new(result.user).serializable_hash.merge(token: result.token), status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end
end
