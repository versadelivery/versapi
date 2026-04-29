class ShopOrderFlowConfigSerializer < ApplicationSerializer
  attributes :statuses

  attribute :available_statuses do |_object|
    ShopOrderFlowConfig::AVAILABLE_STATUSES
  end

  attribute :active_order_statuses do |object|
    object.shop.orders
      .where.not(status: [ :delivered, :cancelled ])
      .distinct
      .pluck(:status)
  end
end
