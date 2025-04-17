class ChangeDecimalToFloatInCatalogItems < ActiveRecord::Migration[8.0]
  def up
    change_column :catalog_items, :price, :float
    change_column :catalog_items, :price_with_discount, :float
    change_column :catalog_items, :measure_interval, :float
    change_column :catalog_items, :min_weight, :float
    change_column :catalog_items, :max_weight, :float
  end

  def down
    change_column :catalog_items, :price, :decimal, precision: 10, scale: 2
    change_column :catalog_items, :price_with_discount, :decimal, precision: 10, scale: 2
    change_column :catalog_items, :measure_interval, :decimal, precision: 10, scale: 2
    change_column :catalog_items, :min_weight, :decimal, precision: 10, scale: 2
    change_column :catalog_items, :max_weight, :decimal, precision: 10, scale: 2
  end
end
