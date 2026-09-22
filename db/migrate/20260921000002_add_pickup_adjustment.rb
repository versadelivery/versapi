class AddPickupAdjustment < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_delivery_configs, :pickup_adjustment_type, :integer, default: 0, null: false
    add_column :shop_delivery_configs, :pickup_adjustment_value, :decimal, precision: 10, scale: 2, default: 0, null: false
    add_column :shop_delivery_configs, :pickup_value_type, :integer, default: 0, null: false
    add_column :orders, :pickup_adjustment_amount, :decimal, precision: 10, scale: 2, default: 0, null: false
  end
end
