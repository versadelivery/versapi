class AddDistanceFieldsToOrderAddresses < ActiveRecord::Migration[8.0]
  def change
    add_column :order_addresses, :latitude, :float
    add_column :order_addresses, :longitude, :float
    add_column :order_addresses, :distance_km, :float
  end
end
