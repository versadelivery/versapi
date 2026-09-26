class AddVoucherPaymentMethods < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_payment_configs, :food_voucher, :boolean, null: false, default: false
  end
end
