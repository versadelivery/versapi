class OrderAddressSerializer < ApplicationSerializer
  attributes :id, :address, :number, :complement, :neighborhood, :reference,
             :latitude, :longitude, :store_latitude, :store_longitude,
             :distance_km, :duration_minutes, :delivery_fee_kind

  attribute :shop_delivery_neighborhood do |object|
    if object.shop_delivery_neighborhood.present?
      ShopDeliveryNeighborhoodSerializer.new(object.shop_delivery_neighborhood)
    end
  end
end
