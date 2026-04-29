class CouponSerializer < ApplicationSerializer
  attributes :code, :discount_type, :value, :minimum_order_value,
             :usage_limit, :usage_count, :starts_at, :expires_at,
             :active, :created_at, :updated_at

  attribute :usable do |object|
    object.usable?
  end

  attribute :expired do |object|
    object.expired?
  end

  attribute :exhausted do |object|
    object.exhausted?
  end
end
