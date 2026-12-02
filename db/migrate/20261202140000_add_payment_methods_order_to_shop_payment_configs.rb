class AddPaymentMethodsOrderToShopPaymentConfigs < ActiveRecord::Migration[8.0]
  def change
    # Ordem escolhida pelo lojista (chaves: cash, credit, debit, food_voucher, store_credit, manual_pix).
    # Vazio = ordem padrão de cada tela. A primeira forma ativa vira a selecionada ao abrir o pagamento.
    add_column :shop_payment_configs, :payment_methods_order, :string, array: true, default: [], null: false
  end
end
