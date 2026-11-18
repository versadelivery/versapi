class AddChannelAvailabilityAndSharedCodeToCatalogItems < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_items, :available_catalog, :boolean, default: true, null: false
    add_column :catalog_items, :available_pdv, :boolean, default: true, null: false
    add_column :catalog_items, :shared_code, :boolean, default: false, null: false
  end
end
