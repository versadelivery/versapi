class Order < ApplicationRecord
  belongs_to :customer, optional: true
  belongs_to :shop
  belongs_to :coupon, optional: true
  has_one :order_address, dependent: :destroy
  has_many :order_items, dependent: :destroy
  has_one :cash_register_transaction, dependent: :destroy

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

  validate :shop_not_delinquent, on: :create

  after_update :broadcast_update
  after_update :handle_cash_register_transaction

  private

  def shop_not_delinquent
    if shop&.billing_delinquent?
      errors.add(:base, "Loja com pagamento pendente. Não é possível criar novos pedidos.")
    end
  end

  def handle_cash_register_transaction
    return unless shop.current_cash_register

    if paid_at_changed? && paid_at.present? && status != "cancelled"
      case payment_method
      when "cash"
        create_or_update_cash_register_transaction(:order_cash)
      when "debit"
        create_or_update_cash_register_transaction(:order_debit)
      when "credit"
        create_or_update_cash_register_transaction(:order_credit)
      when "manual_pix"
        create_or_update_cash_register_transaction(:order_pix)
      end
    end

    if status_changed? && status == "cancelled"
      create_or_update_cash_register_transaction(:order_canceled)
    end
  end

  def create_or_update_cash_register_transaction(kind)
    return cash_register_transaction.update(kind: kind, amount: total_price, description: "Pagamento do pedido ##{id}") if cash_register_transaction.present?
    cash_register_transaction.create(kind: kind, amount: total_price, description: "Pagamento do pedido ##{id}")
  end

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
