class TableSessionSerializer < ApplicationSerializer
  attributes :opened_at, :closed_at, :status, :customer_name,
             :customer_count, :notes, :total_amount, :service_fee_amount, :created_at, :updated_at

  attribute :duration_minutes do |object|
    object.duration_minutes
  end

  attribute :table_number do |object|
    object.table.number
  end

  attribute :table_label do |object|
    object.table.label
  end

  attribute :opened_by_name do |object|
    object.opened_by&.name
  end

  attribute :closed_by_name do |object|
    object.closed_by&.name
  end

  attribute :orders_total do |object|
    object.orders_total
  end

  attribute :orders_count do |object|
    object.orders.where.not(status: :cancelled).count
  end

  attribute :orders do |object|
    object.orders.where.not(status: :cancelled).map do |order|
      {
        id: order.id,
        status: order.status,
        total_price: order.total_price,
        items_count: order.order_items.size,
        items: order.order_items.map { |oi| { name: oi.catalog_item&.name, quantity: oi.quantity, item_type: oi.item_type, weight: oi.weight&.to_f, weight_total: oi.weight_total } },
        created_at: order.created_at
      }
    end
  end
end
