class NullifyOrderAddressesOnNeighborhoodDelete < ActiveRecord::Migration[8.0]
  def change
    remove_foreign_key :order_addresses, :shop_delivery_neighborhoods
    add_foreign_key :order_addresses, :shop_delivery_neighborhoods, on_delete: :nullify
  end
end
