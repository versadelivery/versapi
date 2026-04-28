class ShopFiscalConfigsController < ApplicationController
  def show
    render json: ShopFiscalConfigSerializer.new(fiscal_config)
  end

  def update
    fiscal_config.update!(fiscal_params)
    render json: ShopFiscalConfigSerializer.new(fiscal_config)
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def fiscal_config
    @fiscal_config ||= current_shop.shop_fiscal_config ||
                       current_shop.create_shop_fiscal_config!
  end

  def fiscal_params
    params.permit(
      :api_token, :company_id, :webhook_hmac, :ncm_default, :tax_regime, :environment, :enabled,
      :state_tax_number, :municipal_tax_number,
      :buyer_address_city_ibge_code, :buyer_address_city_name, :buyer_address_state, :buyer_address_postal_code,
      :buyer_consumidor_cpf
    )
  end
end
