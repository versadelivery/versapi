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
      :sunday_second_open,
      :sunday_second_close,
      :monday_active,
      :monday_open,
      :monday_close,
      :monday_second_open,
      :monday_second_close,
      :tuesday_active,
      :tuesday_open,
      :tuesday_close,
      :tuesday_second_open,
      :tuesday_second_close,
      :wednesday_active,
      :wednesday_open,
      :wednesday_close,
      :wednesday_second_open,
      :wednesday_second_close,
      :thursday_active,
      :thursday_open,
      :thursday_close,
      :thursday_second_open,
      :thursday_second_close,
      :friday_active,
      :friday_open,
      :friday_close,
      :friday_second_open,
      :friday_second_close,
      :saturday_active,
      :saturday_open,
      :saturday_close,
      :saturday_second_open,
      :saturday_second_close
    )
  end

  def create_shop_schedule_config_if_not_exists
    current_shop.shop_schedule_config || current_shop.create_shop_schedule_config
  end
end
