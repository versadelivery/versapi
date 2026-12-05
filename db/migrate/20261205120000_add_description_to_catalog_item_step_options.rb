class AddDescriptionToCatalogItemStepOptions < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_item_step_options, :description, :text
  end
end
