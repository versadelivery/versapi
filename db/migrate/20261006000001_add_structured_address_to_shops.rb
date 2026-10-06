class AddStructuredAddressToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :address_street, :string
    add_column :shops, :address_number, :string
    add_column :shops, :address_complement, :string
    add_column :shops, :address_neighborhood, :string
    add_column :shops, :address_city, :string
  end
end
