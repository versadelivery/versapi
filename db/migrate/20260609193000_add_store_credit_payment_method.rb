class AddStoreCreditPaymentMethod < ActiveRecord::Migration[7.2]
  def change
    add_column :shop_payment_configs, :store_credit, :boolean, default: false, null: false
    add_column :shop_payment_configs, :store_credit_adjustment_type, :integer, default: 0, null: false
    add_column :shop_payment_configs, :store_credit_adjustment_value, :decimal, precision: 10, scale: 2, default: "0.0", null: false
    add_column :shop_payment_configs, :store_credit_value_type, :integer, default: 0, null: false
  end
end
