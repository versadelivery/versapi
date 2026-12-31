class ShopPaymentConfigsController < ApplicationController
  def show
    if current_shop
      render json: serializer_for_user.new(current_shop.shop_payment_config)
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

  def generate_pix_key_otp
    result = ShopPaymentConfigs::Interactors::GeneratePixKeyOtp.call(shop: current_shop)

    if result.success?
      render json: { message: "Código OTP enviado para o e-mail do dono da loja." }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def update_pix_key
    result = ShopPaymentConfigs::Interactors::UpdatePixKey.call(
      shop: current_shop,
      params: pix_key_params
    )

    if result.success?
      render json: ShopPaymentConfigSerializer.new(result.shop_payment_config)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  # Quem só lança pedido (PDV) lê as formas de pagamento sem os dados sensíveis da conta
  def serializer_for_user
    return ShopPaymentConfigSerializer if current_user.nil? || current_user.master? || current_user.can?("settings.manage", shop: current_shop)

    ShopPaymentConfigPdvSerializer
  end

  def shop_payment_config_params
    params.require(:shop_payment_config).permit(
      :cash,
      :debit,
      :credit,
      :store_credit,
      :food_voucher,
      :manual_pix,
      :manual_pix_payment_moment,
      :allow_split_payment,
      :cash_pdv, :debit_pdv, :credit_pdv, :manual_pix_pdv, :store_credit_pdv, :food_voucher_pdv,
      :cash_adjustment_type, :cash_adjustment_value, :cash_value_type,
      :debit_adjustment_type, :debit_adjustment_value, :debit_value_type,
      :credit_adjustment_type, :credit_adjustment_value, :credit_value_type,
      :store_credit_adjustment_type, :store_credit_adjustment_value, :store_credit_value_type,
      :food_voucher_adjustment_type, :food_voucher_adjustment_value, :food_voucher_value_type,
      :manual_pix_adjustment_type, :manual_pix_adjustment_value, :manual_pix_value_type,
      :service_fee_enabled, :service_fee_percentage,
      :asaas_pix, :asaas_api_key, :asaas_webhook_token, :asaas_document,
      :asaas_pix_adjustment_type, :asaas_pix_adjustment_value, :asaas_pix_value_type,
      :asaas_pix_expiration_minutes,
      payment_methods_order: []
    )
  end

  def pix_key_params
    params.require(:shop_payment_config).permit(:pix_key, :otp_code)
  end
end
