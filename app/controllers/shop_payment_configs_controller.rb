class ShopPaymentConfigsController < ApplicationController
  def show
    if current_shop
      render json: ShopPaymentConfigSerializer.new(current_shop.shop_payment_config)
    else
      render json: { error: "Shop not found" }, status: :not_found
    end
  end

  def update
    result = ShopPaymentConfigs::Interactors::Update.call(
      params: shop_payment_config_params,
      shop: current_shop
    )

    if result.success?
      render json: ShopPaymentConfigSerializer.new(result.shop_payment_config)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def shop_payment_config_params
    params.require(:shop_payment_config).permit(
      :cash,
      :debit,
      :credit,
      :manual_pix
    )
  end
end
