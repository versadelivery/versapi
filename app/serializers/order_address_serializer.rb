class OrderAddressSerializer < ApplicationSerializer
  attributes :id, :address, :number, :complement, :neighborhood, :reference

  attribute :shop_delivery_neighborhood do |object|
    if object.shop_delivery_neighborhood.present?
      ShopDeliveryNeighborhoodSerializer.new(object.shop_delivery_neighborhood)
    end
  end
end