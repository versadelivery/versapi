class CreateShopDeliveryConfigs < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_delivery_configs do |t|
      t.references :shop, null: false, foreign_key: true
      t.integer :delivery_fee_kind
      t.float :amount

      t.timestamps
    end
  end
end
