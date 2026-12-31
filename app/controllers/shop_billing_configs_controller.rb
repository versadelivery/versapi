class ShopBillingConfigsController < ApplicationController
  def show
    config = current_group.shop_billing_config

    if config
      render json: ShopBillingConfigSerializer.new(config)
    else
      render json: { data: nil }
    end
  end

  def update
    config = current_group.shop_billing_config || current_group.build_shop_billing_config(shop: current_group.primary_shop)

    if config.update(billing_config_params)
      render json: ShopBillingConfigSerializer.new(config)
    else
      render json: { error: config.errors.full_messages }, status: :unprocessable_entity
    end
  end

  private

  def billing_config_params
    params.require(:shop_billing_config).permit(:document, :billing_email, :billing_active)
  end
end
