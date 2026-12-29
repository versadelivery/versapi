# Formas de pagamento para o cliente anônimo da loja: nunca chaves, token ou documento do Asaas
class ShopPaymentConfigPublicSerializer < ShopPaymentConfigPdvSerializer
  attributes :asaas_pix, :asaas_pix_adjustment_type, :asaas_pix_adjustment_value, :asaas_pix_value_type,
             :asaas_pix_expiration_minutes

  # O checkout só precisa da chave quando o PIX manual é pago ao fazer o pedido
  attribute :pix_key do |object|
    object.pix_key if object.manual_pix && object.manual_pix_payment_moment.to_s == "on_order"
  end
end
