class AddAddressStateToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :address_state, :string
  end
end
