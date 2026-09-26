class AddVoucherPaymentAdjustments < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_payment_configs, :food_voucher_adjustment_type, :integer, null: false, default: 0
    add_column :shop_payment_configs, :food_voucher_adjustment_value, :decimal, precision: 10, scale: 2, null: false, default: 0
    add_column :shop_payment_configs, :food_voucher_value_type, :integer, null: false, default: 0
  end
end
