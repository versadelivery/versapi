class ShopDeliveryDistanceTierSerializer < ApplicationSerializer
  attributes :id, :min_km, :max_km, :amount, :min_value_free_delivery
end
