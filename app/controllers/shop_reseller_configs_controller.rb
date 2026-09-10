class ShopResellerConfigsController < ApplicationController
  def show
    config = current_shop.shop_reseller_config || current_shop.create_shop_reseller_config!
    render json: ShopResellerConfigSerializer.new(config)
  end

  def update
    config = current_shop.shop_reseller_config || current_shop.create_shop_reseller_config!

    if config.update(reseller_config_params)
      render json: ShopResellerConfigSerializer.new(config)
    else
      render json: { error: config.errors.full_messages.first }, status: :unprocessable_entity
    end
  end

  private

  def reseller_config_params
    params.require(:shop_reseller_config).permit(:pix_key, :pix_key_type, :document, :bank_name, :bank_agency, :bank_account)
  end
end
