class AddActiveToCatalogItems < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_items, :active, :boolean, default: true, null: false
  end
end
