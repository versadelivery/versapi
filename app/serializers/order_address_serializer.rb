class OrderAddressSerializer < ApplicationSerializer
  attributes :id, :address, :number, :complement, :neighborhood, :reference

  attribute :shop_delivery_neighborhood do |object|
    ShopDeliveryNeighborhoodSerializer.new(object.shop_delivery_neighborhood)
  end
end