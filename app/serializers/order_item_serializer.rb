class OrderItemSerializer < ApplicationSerializer
  attributes :name, :observation, :quantity, :price, :price_with_discount, :total_price, :item_type

  attribute :catalog_item do |object|
    CatalogItemSerializer.new(object.catalog_item)
  end
end
