class CreateShopDeliveryNeighborhoods < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_delivery_neighborhoods do |t|
      t.references :shop_delivery_config, null: false, foreign_key: true
      t.string :name
      t.float :amount
      t.float :min_value_free_delivery

      t.timestamps
    end
  end
end
