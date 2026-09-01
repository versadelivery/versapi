class ShopDeliveryConfigSerializer < ApplicationSerializer
  attributes :delivery_fee_kind, :amount, :min_value_free_delivery, :minimum_order_value,
             :price_per_km, :base_fee, :max_delivery_distance_km

  attribute :shop_delivery_neighborhoods do |object|
    ShopDeliveryNeighborhoodSerializer.new(object.shop_delivery_neighborhoods)
  end
end
