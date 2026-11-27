class OrderSummarySerializer < ApplicationSerializer
  attributes :id, :total_price, :total_items_price, :delivery_fee, :pickup_adjustment_amount, :withdrawal, :payment_method, :created_at, :paid_at

  # Pagamento dividido: as 2 partes (vazio quando o pedido tem uma forma só)
  attribute :payments do |object|
    object.order_payments.sort_by(&:id).map { |p| { payment_method: p.payment_method, amount: p.amount.to_f, adjustment_amount: p.adjustment_amount.to_f } }
  end

  attribute :status do |object|
    object.status.to_s
  end

  attribute :items_count do |object|
    object.order_items.size
  end
end
