class ResetActiveDefaultsOnCatalogItemsAndGroups < ActiveRecord::Migration[8.0]
  def change
    # Set default values for existing nil records (just in case)
    CatalogItem.where(active: nil).update_all(active: true)
    CatalogGroup.where(active: nil).update_all(active: true)

    change_column_default :catalog_items, :active, from: nil, to: true
    change_column_null :catalog_items, :active, false, true

    change_column_default :catalog_groups, :active, from: nil, to: true
    change_column_null :catalog_groups, :active, false, true
  end
end
