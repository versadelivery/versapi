# Formas de pagamento para quem lança pedido (PDV) sem permissão de configurar a loja:
# sem chave PIX, chaves/tokens do Asaas nem documento.
class ShopPaymentConfigPdvSerializer < ApplicationSerializer
  set_type :shop_payment_config

  attributes :cash, :debit, :credit, :store_credit, :food_voucher, :manual_pix,
             :manual_pix_payment_moment, :allow_split_payment, :payment_methods_order,
             :cash_pdv, :debit_pdv, :credit_pdv, :manual_pix_pdv, :store_credit_pdv, :food_voucher_pdv,
             :cash_adjustment_type, :cash_adjustment_value, :cash_value_type,
             :debit_adjustment_type, :debit_adjustment_value, :debit_value_type,
             :credit_adjustment_type, :credit_adjustment_value, :credit_value_type,
             :store_credit_adjustment_type, :store_credit_adjustment_value, :store_credit_value_type,
             :food_voucher_adjustment_type, :food_voucher_adjustment_value, :food_voucher_value_type,
             :manual_pix_adjustment_type, :manual_pix_adjustment_value, :manual_pix_value_type,
             :service_fee_enabled, :service_fee_percentage
end
