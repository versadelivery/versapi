class AddPriceToCatalogItemStepOptions < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_item_step_options, :price, :decimal, precision: 10, scale: 2, default: "0.0", null: false
  end
end
