class AddActiveToCatalogGroups < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_groups, :active, :boolean, default: true, null: false
  end
end
