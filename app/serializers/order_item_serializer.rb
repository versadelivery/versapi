class OrderItemSerializer < ApplicationSerializer
  attributes :name, :observation, :quantity, :price, :price_with_discount, :total_price, :item_type, :weight

  attribute :catalog_item do |object|
    CatalogItemSerializer.new(object.catalog_item)
  end

  attribute :complements do |object|
    object.order_item_complements.map do |oic|
      {
        id: oic.catalog_complement_option.id,
        name: oic.catalog_complement_option.name,
        price: oic.catalog_complement_option.price
      }
    end
  end
end
