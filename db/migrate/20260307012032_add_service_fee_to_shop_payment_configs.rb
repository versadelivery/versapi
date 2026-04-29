class AddServiceFeeToShopPaymentConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_payment_configs, :service_fee_enabled, :boolean, default: false, null: false
    add_column :shop_payment_configs, :service_fee_percentage, :decimal, precision: 5, scale: 2, default: 10.0, null: false
  end
end
