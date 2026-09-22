class OrderSummarySerializer < ApplicationSerializer
  attributes :id, :total_price, :total_items_price, :delivery_fee, :pickup_adjustment_amount, :withdrawal, :payment_method, :created_at, :paid_at

  attribute :status do |object|
    object.status.to_s
  end

  attribute :items_count do |object|
    object.order_items.size
  end
end
