class Order < ApplicationRecord
  belongs_to :customer
  belongs_to :shop
  has_one :order_address, dependent: :destroy
  has_many :order_items, dependent: :destroy

  enum :status, {
    received: 0,
    accepted: 1,
    in_analysis: 2,
    in_preparation: 3,
    ready: 4,
    left_for_delivery: 5,
    delivered: 6,
    cancelled: 7
  }

  enum :payment_method, {
    cash: 0,
    debit: 1,
    credit: 2,
    manual_pix: 3
  }

  enum :cancellation_reason_type, {
    client_requested: 0,
    payment_rejected: 1,
    out_of_stock: 2,
    delivery_unavailable: 3,
    other: 4
  }, prefix: :cancelled_for

  after_update :broadcast_update

  private

  def broadcast_update
    ActionCable.server.broadcast("order_#{id}", {
      event: "order_updated",
      data: OrderSerializer.new(self)
    })

    ActionCable.server.broadcast("order_admin_#{shop_id}", {
      event: "order_updated", 
      data: OrderSerializer.new(Order.where(shop_id: shop_id))
    })

    ActionCable.server.broadcast("customer_orders_#{customer_id}", {
      event: "orders_updated",
      data: OrderSerializer.new(Order.where(customer_id: customer_id).order(created_at: :desc))
    })
  end
end
