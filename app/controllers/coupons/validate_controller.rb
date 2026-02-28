class Coupons::ValidateController < ApplicationController
  skip_before_action :authenticate_request!

  def create
    result = Coupons::Interactors::Validate.call(
      code: params[:code],
      shop_id: params[:shop_id]
    )

    if result.success?
      render json: CouponSerializer.new(result.coupon), status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end
end
