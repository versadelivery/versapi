class ShopDeliveryDistanceTierSerializer < ApplicationSerializer
  attributes :id, :min_km, :max_km, :amount
end
