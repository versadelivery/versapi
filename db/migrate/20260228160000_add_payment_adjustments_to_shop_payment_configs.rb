class AddPaymentAdjustmentsToShopPaymentConfigs < ActiveRecord::Migration[8.0]
  def change
    %w[cash debit credit manual_pix].each do |method|
      add_column :shop_payment_configs, :"#{method}_adjustment_type", :integer, default: 0, null: false
      add_column :shop_payment_configs, :"#{method}_adjustment_value", :decimal, precision: 10, scale: 2, default: 0, null: false
      add_column :shop_payment_configs, :"#{method}_value_type", :integer, default: 0, null: false
    end
  end
end
