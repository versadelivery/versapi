class OrderSerializer < ApplicationSerializer
  # Lista de pedidos do painel do lojista: formato enxuto de itens e loja serializada uma vez só.
  def self.board(orders, summary: true)
    new(orders, params: { summary: summary, shop_cache: {} })
  end

  attributes :id, :total_price, :total_items_price, :delivery_fee, :discount_amount, :payment_adjustment_amount, :pickup_adjustment_amount, :manual_adjustment, :withdrawal, :payment_method, :change_for, :manual_pix_payment_moment, :created_at, :paid_at, :delivery_person, :table_session_id, :accepted_at, :ready_at, :left_for_delivery_at, :asaas_pix_code, :asaas_pix_expires_at, :cancellation_reason, :cancellation_reason_type, :observation, :scheduled_for, :scheduled_confirmed_at, :scheduled_released_at

  # Pagamento dividido: as 2 partes (vazio quando o pedido tem uma forma só)
  attribute :payments do |object|
    object.order_payments.sort_by(&:id).map { |p| { payment_method: p.payment_method, amount: p.amount.to_f, adjustment_amount: p.adjustment_amount.to_f } }
  end

  # Agendado e ainda aguardando o horário (fica na aba "Agendados", fora do fluxo normal)
  attribute :scheduled_pending do |object|
    object.scheduled_pending?
  end

  attribute :table_number do |object|
    object.table_session&.table&.number
  end

  attribute :coupon_code do |object|
    object.coupon&.code
  end

  # Tipo/valor do cupom: o painel e o app refazem o desconto ao editar itens (percentual acompanha, fixo limita nos itens)
  attribute :coupon_discount_type do |object|
    object.coupon&.discount_type
  end

  attribute :coupon_value do |object|
    object.coupon&.value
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

  # Em lista (painel, carga inicial) a loja é a mesma em todos os pedidos e o serializador dela é caro
  # (horários, faixas de cobrança, imagem). Com `shop_cache` ele roda uma vez por loja, não uma vez por pedido.
  attribute :shop do |object, params|
    cache = params&.fetch(:shop_cache, nil)
    next ReducedShopSerializer.new(object.shop) if cache.nil?

    cache[object.shop_id] ||= ReducedShopSerializer.new(object.shop).serializable_hash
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
