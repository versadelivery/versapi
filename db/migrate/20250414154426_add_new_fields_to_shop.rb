class AddNewFieldsToShop < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :address, :string
    add_column :shops, :description, :text
  end
end
