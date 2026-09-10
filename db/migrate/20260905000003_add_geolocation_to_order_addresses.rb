class AddGeolocationToOrderAddresses < ActiveRecord::Migration[8.0]
  def change
    add_column :order_addresses, :latitude, :decimal, precision: 10, scale: 7
    add_column :order_addresses, :longitude, :decimal, precision: 10, scale: 7
    add_column :order_addresses, :store_latitude, :decimal, precision: 10, scale: 7
    add_column :order_addresses, :store_longitude, :decimal, precision: 10, scale: 7
    add_column :order_addresses, :distance_km, :decimal, precision: 6, scale: 2
    add_column :order_addresses, :duration_minutes, :integer
    add_column :order_addresses, :delivery_fee_kind, :integer
  end
end
