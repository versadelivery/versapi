class ShopDeliveryConfigsController < ApplicationController
  def show
    if current_shop
      render json: ShopDeliveryConfigSerializer.new(current_shop.shop_delivery_config)
    else
      render json: { error: "Shop not found" }, status: :not_found
    end
  end

  def update
    result = ShopDeliveryConfigs::Interactors::Update.call(
      params: shop_delivery_config_params,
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
      :price_per_km,
      :base_fee,
      :max_delivery_distance_km
    )
  end
end
