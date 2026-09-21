class AddPrepareMethodsLimitToCatalogItems < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_items, :prepare_methods_limit, :integer
  end
end
