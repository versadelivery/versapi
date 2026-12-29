class ShopDeliveryConfigsController < ApplicationController
  def show
    if current_shop
      render json: ShopDeliveryConfigSerializer.new(current_shop.shop_delivery_config)
    else
      render json: { error: "Shop not found" }, status: :not_found
    end
  end

  def update
    result = ShopDeliveryConfigs::Organizers::Update.call(
      params: shop_delivery_config_params,
      distance_tiers: distance_tiers_params,
      shop: current_shop
    )

    if result.success?
      render json: ShopDeliveryConfigSerializer.new(result.shop_delivery_config)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def shop_delivery_config_params
    params.require(:shop_delivery_config).permit(
      :delivery_fee_kind,
      :amount,
      :min_value_free_delivery,
      :minimum_order_value,
      :latitude,
      :longitude,
      :location_address,
      :max_delivery_distance_km,
      :pickup_adjustment_type,
      :pickup_adjustment_value,
      :pickup_value_type,
      :accepts_delivery,
      :accepts_pickup,
      :delivery_time_min,
      :delivery_time_max
    )
  end

  def distance_tiers_params
    return nil unless params[:shop_delivery_config].key?(:distance_tiers)

    params.require(:shop_delivery_config)
          .permit(distance_tiers: [ :min_km, :max_km, :amount, :min_value_free_delivery ])
          .fetch(:distance_tiers, [])
  end
end
