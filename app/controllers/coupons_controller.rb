class CouponsController < ApplicationController
  before_action :set_coupon, only: [ :show, :update, :destroy ]

  def index
    result = Coupons::Interactors::List.call(shop: current_shop)

    if result.success?
      render json: CouponSerializer.new(result.coupons)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def show
    render json: CouponSerializer.new(@coupon)
  end

  def create
    result = Coupons::Interactors::Create.call(
      shop: current_shop,
      params: coupon_params
    )

    if result.success?
      render json: CouponSerializer.new(result.coupon), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def update
    result = Coupons::Interactors::Update.call(
      shop: current_shop,
      coupon: @coupon,
      params: coupon_params
    )

    if result.success?
      render json: CouponSerializer.new(@coupon.reload), status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def destroy
    result = Coupons::Interactors::Destroy.call(
      shop: current_shop,
      coupon: @coupon
    )

    if result.success?
      render json: { message: "Coupon deleted successfully" }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def coupon_params
    params.permit(:code, :discount_type, :value, :minimum_order_value,
                  :usage_limit, :usage_count, :starts_at, :expires_at, :active)
  end

  def set_coupon
    @coupon = Coupon.find_by(id: params[:id])
    render json: { error: "Coupon not found" }, status: :not_found unless @coupon
  end
end
