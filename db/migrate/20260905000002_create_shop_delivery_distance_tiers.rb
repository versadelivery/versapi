class CreateShopDeliveryDistanceTiers < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_delivery_distance_tiers do |t|
      t.references :shop_delivery_config, null: false, foreign_key: true
      t.decimal :min_km, precision: 6, scale: 2, null: false
      t.decimal :max_km, precision: 6, scale: 2
      t.decimal :amount, precision: 10, scale: 2, null: false

      t.timestamps
    end

    add_index :shop_delivery_distance_tiers, [ :shop_delivery_config_id, :min_km ],
              name: "index_delivery_distance_tiers_on_config_and_min_km"
  end
end
