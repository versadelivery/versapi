class OrderAddressSerializer < ApplicationSerializer
  attributes :id, :address, :complement, :neighborhood, :reference, :distance_km, :latitude, :longitude

  attribute :shop_delivery_neighborhood do |object|
    if object.shop_delivery_neighborhood.present?
      ShopDeliveryNeighborhoodSerializer.new(object.shop_delivery_neighborhood)
    end
  end
end
