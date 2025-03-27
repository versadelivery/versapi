class ShopsController < ApplicationController
  skip_before_action :authenticate_request!, only: [ :create ]

  def create
    result = Shops::Organizers::Create.call(
      shop_params: shop_params,
      user_params: user_params
    )

    if result.success?
      render json: { token: result.token }, status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def shop_params
    params.require(:shop).permit(:name, :cellphone)
  end

  def user_params
    params.require(:shop_user).permit(:name, :email, :password)
  end
end
