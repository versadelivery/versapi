class OrderAddressSerializer < ApplicationSerializer
  attributes :id, :address, :number, :complement, :reference,
             :latitude, :longitude, :store_latitude, :store_longitude,
             :distance_km, :duration_minutes, :delivery_fee_kind

  # Loja com taxa por bairro não grava o texto: o nome vem do bairro cadastrado na loja
  attribute :neighborhood do |object|
    object.neighborhood.presence || object.shop_delivery_neighborhood&.name
  end

  attribute :shop_delivery_neighborhood do |object|
    if object.shop_delivery_neighborhood.present?
      ShopDeliveryNeighborhoodSerializer.new(object.shop_delivery_neighborhood)
    end
  end
end
