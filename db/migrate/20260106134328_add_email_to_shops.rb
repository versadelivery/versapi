class AddEmailToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :email, :string
  end
end
