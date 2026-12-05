class AddActiveToCatalogItemStepOptions < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_item_step_options, :active, :boolean, null: false, default: true
  end
end
