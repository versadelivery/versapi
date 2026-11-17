class ShopDeliveryConfigSerializer < ApplicationSerializer
  attributes :delivery_fee_kind, :amount, :min_value_free_delivery, :minimum_order_value,
             :latitude, :longitude, :location_address, :max_delivery_distance_km,
             :pickup_adjustment_type, :pickup_adjustment_value, :pickup_value_type,
             :accepts_delivery, :accepts_pickup, :delivery_time_min, :delivery_time_max

  attribute :shop_delivery_neighborhoods do |object|
    ShopDeliveryNeighborhoodSerializer.new(object.shop_delivery_neighborhoods)
  end

  attribute :shop_delivery_distance_tiers do |object|
    ShopDeliveryDistanceTierSerializer.new(object.shop_delivery_distance_tiers.ordered)
  end
end
