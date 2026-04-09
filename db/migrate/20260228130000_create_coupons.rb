class CreateCoupons < ActiveRecord::Migration[8.0]
  def change
    create_table :coupons do |t|
      t.references :shop, null: false, foreign_key: true
      t.string     :code, null: false
      t.integer    :discount_type, null: false, default: 0
      t.decimal    :value, precision: 10, scale: 2, null: false
      t.decimal    :minimum_order_value, precision: 10, scale: 2, default: 0
      t.integer    :usage_limit
      t.integer    :usage_count, null: false, default: 0
      t.datetime   :starts_at
      t.datetime   :expires_at
      t.boolean    :active, null: false, default: true
      t.timestamps
    end

    add_index :coupons, [ :shop_id, :code ], unique: true
  end
end
