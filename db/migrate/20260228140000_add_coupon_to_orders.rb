class AddCouponToOrders < ActiveRecord::Migration[8.0]
  def change
    add_reference :orders, :coupon, null: true, foreign_key: true
    add_column :orders, :discount_amount, :decimal, precision: 10, scale: 2, default: 0
  end
end
