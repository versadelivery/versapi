class AddAccentColorToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :accent_color, :string
  end
end
