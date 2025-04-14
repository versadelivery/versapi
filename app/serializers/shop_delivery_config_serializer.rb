class ShopDeliveryConfigSerializer < ApplicationSerializer
  attributes :delivery_fee_kind, :amount

  attribute :shop_delivery_neighborhoods do |object|
    ShopDeliveryNeighborhoodSerializer.new(object.shop_delivery_neighborhoods)
  end
end
