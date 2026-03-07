class ShopOrderFlowConfigsController < ApplicationController
  def show
    config = current_shop.shop_order_flow_config || current_shop.create_shop_order_flow_config!
    render json: ShopOrderFlowConfigSerializer.new(config)
  end

  def update
    result = ShopOrderFlowConfigs::Interactors::Update.call(
      params: shop_order_flow_config_params,
      shop: current_shop
    )

    if result.success?
      render json: ShopOrderFlowConfigSerializer.new(result.shop_order_flow_config)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def shop_order_flow_config_params
    params.require(:shop_order_flow_config).permit(statuses: [])
  end
end
