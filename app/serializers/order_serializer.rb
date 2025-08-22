class OrderSerializer < ApplicationSerializer
  attributes :id, :status, :total_price, :total_items_price, :total_items_price, :delivery_fee, :withdrawal, :payment_method, :created_at, :paid_at, :delivery_person

  attribute :items do |object|
    OrderItemSerializer.new(object.order_items)
  end

  attribute :address do |object|
    OrderAddressSerializer.new(object.order_address)
  end

  attribute :shop do |object|
    ReducedShopSerializer.new(object.shop)
  end

  attribute :customer do |object|
    CustomerSerializer.new(object.customer)
  end
end
