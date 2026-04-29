class OrderReviewSerializer < ApplicationSerializer
  attributes :rating, :comment, :created_at

  attribute :order_id do |object|
    object.order_id
  end

  attribute :customer_name do |object|
    object.order&.customer_name || object.customer&.name
  end
end
