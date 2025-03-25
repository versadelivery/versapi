class ShopsController < ApplicationController
  def create
    result = Shops::Organizers::Create.call(
      shop_params: shop_params,
      shop_user_params: shop_user_params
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

  def shop_user_params
    params.require(:shop_user).permit(:name, :email, :password)
  end
end
