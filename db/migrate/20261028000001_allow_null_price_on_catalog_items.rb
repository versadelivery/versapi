class AllowNullPriceOnCatalogItems < ActiveRecord::Migration[8.0]
  def change
    change_column_null :catalog_items, :price, true
  end
end
