class CreateShopOrderFlowConfigs < ActiveRecord::Migration[8.0]
  def change
    create_table :shop_order_flow_configs do |t|
      t.references :shop, null: false, foreign_key: true, index: { unique: true }
      t.jsonb :statuses, null: false, default: [ "received", "accepted", "in_preparation", "ready", "left_for_delivery", "delivered" ]

      t.timestamps
    end
  end
end
