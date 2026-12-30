class AddStepImagesEnabledToCatalogItems < ActiveRecord::Migration[8.0]
  def change
    add_column :catalog_items, :step_images_enabled, :boolean, default: false, null: false
  end
end
