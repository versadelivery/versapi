class AddAsaasPixToShopPaymentConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_payment_configs, :asaas_pix, :boolean, default: false, null: false
    add_column :shop_payment_configs, :asaas_api_key, :string
    add_column :shop_payment_configs, :asaas_webhook_token, :string
    add_column :shop_payment_configs, :asaas_pix_adjustment_type, :integer, default: 0, null: false
    add_column :shop_payment_configs, :asaas_pix_adjustment_value, :decimal, precision: 10, scale: 2, default: "0.0", null: false
    add_column :shop_payment_configs, :asaas_pix_value_type, :integer, default: 0, null: false
    add_column :shop_payment_configs, :asaas_pix_expiration_minutes, :integer, default: 30, null: false
  end
end
