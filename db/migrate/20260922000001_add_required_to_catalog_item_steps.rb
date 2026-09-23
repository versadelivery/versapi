class AddRequiredToCatalogItemSteps < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_item_steps, :required, :boolean, default: true, null: false
  end
end
