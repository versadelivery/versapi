class AdjustShopDeliveryNeighborhoodToNullableInOrderAddresses < ActiveRecord::Migration[8.0]
  def change
    change_column_null :order_addresses, :shop_delivery_neighborhood_id, true
  end
end
