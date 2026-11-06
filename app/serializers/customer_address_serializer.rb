class CustomerAddressSerializer < ApplicationSerializer
  attributes :id, :address, :number, :neighborhood, :shop_delivery_neighborhood_id,
             :complement, :reference, :is_default

  attribute(:latitude) { |object| object.latitude&.to_f }
  attribute(:longitude) { |object| object.longitude&.to_f }
end
