class AddCatalogCustomizationToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :welcome_message, :text
    add_column :shops, :banner_text, :string
    add_column :shops, :banner_active, :boolean, default: false, null: false
    add_column :shops, :header_color, :string
    add_column :shops, :background_color, :string
    add_column :shops, :group_color, :string
    add_column :shops, :catalog_layout, :integer, default: 0, null: false
  end
end
