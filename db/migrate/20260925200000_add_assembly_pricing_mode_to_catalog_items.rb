class AddAssemblyPricingModeToCatalogItems < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_items, :assembly_pricing_mode, :string, default: "sum", null: false
  end
end
