class OrderItemSerializer < ApplicationSerializer
  attributes :observation, :quantity, :price, :total_price, :item_type

  attribute :catalog_item do |object|
    CatalogItemSerializer.new(object.catalog_item)
  end
end
