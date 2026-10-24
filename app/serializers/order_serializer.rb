class OrderSerializer < ApplicationSerializer
  attributes :id, :total_price, :total_items_price, :delivery_fee, :discount_amount, :payment_adjustment_amount, :pickup_adjustment_amount, :manual_adjustment, :withdrawal, :payment_method, :manual_pix_payment_moment, :created_at, :paid_at, :delivery_person, :table_session_id, :accepted_at, :ready_at, :left_for_delivery_at, :asaas_pix_code, :asaas_pix_expires_at, :cancellation_reason, :cancellation_reason_type, :observation

  attribute :table_number do |object|
    object.table_session&.table&.number
  end

  attribute :coupon_code do |object|
    object.coupon&.code
  end

  attribute :status do |object|
    object.status.to_s
  end

  attribute :items do |object, params|
    serializer = params&.fetch(:summary, false) ? OrderItemSummarySerializer : OrderItemSerializer
    serializer.new(object.order_items)
  end

  attribute :address do |object|
    OrderAddressSerializer.new(object.order_address)
  end

  attribute :shop do |object|
    ReducedShopSerializer.new(object.shop)
  end

  attribute :customer do |object|
    if object.customer.present?
      CustomerSerializer.new(object.customer)
    else
      {
        data: {
          id: nil,
          type: "customer",
          attributes: {
            id: nil,
            name: object.customer_name || "Cliente PDV",
            cellphone: object.customer_phone || "N/A",
            email: nil
          }
        }
      }
    end
  end
end
