class AddStatusTextColorToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :status_text_color, :string
  end
end
