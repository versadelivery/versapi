class OrderSerializer < ApplicationSerializer
  attributes :id, :status, :total_price, :total_items_price, :delivery_fee, :withdrawal, :payment_method, :created_at, :updated_at, :items_count

  attribute :items do |object|
    OrderItemSerializer.new(object.order_items)
  end
end
