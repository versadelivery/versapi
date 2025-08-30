class ShopScheduleConfigsController < ApplicationController
  before_action :create_shop_schedule_config_if_not_exists

  def show
    if current_shop
      render json: ShopScheduleConfigSerializer.new(current_shop.shop_schedule_config)
    else
      render json: { error: "Shop not found" }, status: :not_found
    end
  end

  def update
    result = ShopScheduleConfigs::Interactors::Update.call(
      params: shop_schedule_config_params,
      shop: current_shop
    )

    if result.success?
      render json: ShopScheduleConfigSerializer.new(result.shop_schedule_config)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def shop_schedule_config_params
    params.require(:shop_schedule_config).permit(
      :sunday_active,
      :sunday_open,
      :sunday_close,
      :monday_active,
      :monday_open,
      :monday_close,
      :tuesday_active,
      :tuesday_open,
      :tuesday_close,
      :wednesday_active,
      :wednesday_open,
      :wednesday_close,
      :thursday_active,
      :thursday_open,
      :thursday_close,
      :friday_active,
      :friday_open,
      :friday_close,
      :saturday_active,
      :saturday_open,
      :saturday_close
    )
  end

  def create_shop_schedule_config_if_not_exists
    current_shop.shop_schedule_config || current_shop.create_shop_schedule_config
  end
end
