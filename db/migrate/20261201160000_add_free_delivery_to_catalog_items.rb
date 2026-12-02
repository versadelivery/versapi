class AddFreeDeliveryToCatalogItems < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_items, :free_delivery_enabled, :boolean, default: false, null: false
    add_column :catalog_items, :free_delivery_scope, :integer, default: 0, null: false
    add_column :catalog_items, :free_delivery_max_distance_km, :decimal, precision: 6, scale: 2

    create_table :catalog_items_free_delivery_neighborhoods do |t|
      t.references :catalog_item, null: false, foreign_key: { on_delete: :cascade },
                   index: { name: "index_item_free_delivery_neighborhoods_on_item_id" }
      t.references :shop_delivery_neighborhood, null: false, foreign_key: { on_delete: :cascade },
                   index: { name: "index_item_free_delivery_neighborhoods_on_neighborhood_id" }
      t.timestamps
    end

    add_index :catalog_items_free_delivery_neighborhoods,
              [ :catalog_item_id, :shop_delivery_neighborhood_id ],
              unique: true,
              name: "index_catalog_items_free_delivery_neighborhoods_unique"
  end
end
