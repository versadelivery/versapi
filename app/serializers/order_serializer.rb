class OrderSerializer < ApplicationSerializer
  # Lista de pedidos do painel do lojista: formato enxuto de itens e loja serializada uma vez só.
  def self.board(orders, summary: true)
    new(orders, params: { staff: true, summary: summary, shop_cache: {} })
  end

  # Sem `staff: true` a saída é a do cliente (fail closed): sem documento e faturamento da loja
  def self.staff(order)
    new(order, params: { staff: true })
  end

  # Visitante sem login: além disso, sem contato do cliente nem coordenadas
  def self.anonymous(orders)
    new(orders, params: { anonymous: true })
  end

  def self.mask_phone(phone)
    phone.present? ? "•••••#{phone.to_s.last(4)}" : phone
  end

  attributes :id, :group_id, :total_price, :total_items_price, :delivery_fee, :discount_amount, :payment_adjustment_amount, :pickup_adjustment_amount, :manual_adjustment, :withdrawal, :payment_method, :change_for, :manual_pix_payment_moment, :created_at, :paid_at, :delivery_person, :table_session_id, :accepted_at, :ready_at, :left_for_delivery_at, :asaas_pix_code, :asaas_pix_expires_at, :cancellation_reason, :cancellation_reason_type, :scheduled_for, :scheduled_confirmed_at, :scheduled_released_at, :public_token

  attribute :published_shops_count do |object, params|
    cache = params&.fetch(:shop_cache, nil)
    if cache
      cache["published_count_#{object.group_id}"] ||= object.shop&.published_shops_count.to_i
    else
      object.shop&.published_shops_count.to_i
    end
  end

  attribute :is_multishop do |object, params|
    cache = params&.fetch(:shop_cache, nil)
    count = if cache
      cache["published_count_#{object.group_id}"] ||= object.shop&.published_shops_count.to_i
    else
      object.shop&.published_shops_count.to_i
    end
    count > 1
  end

  # `observation` é o texto único que conector e app já instalados conhecem: pedido + entrega, rotulada.
  # Quem mostra as duas separadas lê `order_observation` e `delivery_observation`.
  attribute :observation, &:combined_observation
  attribute :order_observation, &:observation
  attribute :delivery_observation, &:visible_delivery_observation

  # Pagamento dividido: as 2 partes (vazio quando o pedido tem uma forma só)
  attribute :payments do |object|
    object.order_payments.sort_by(&:id).map { |p| { payment_method: p.payment_method, amount: p.amount.to_f, adjustment_amount: p.adjustment_amount.to_f } }
  end

  # Chave PIX da loja para pagamento manual online (on_order); oculta em on_delivery ou outras formas
  attribute :manual_pix_key do |object, params|
    uses_manual_pix = object.payment_method == "manual_pix" ||
                      object.order_payments.any? { |p| p.payment_method == "manual_pix" }
    next nil unless uses_manual_pix

    payment_config =
      if params&.key?(:shop_cache)
        params[:shop_cache]["payment_config_#{object.shop_id}"] ||= object.shop&.shop_payment_config
      else
        object.shop&.shop_payment_config
      end
    moment = object.manual_pix_payment_moment.presence || payment_config&.manual_pix_payment_moment
    next nil unless moment == "on_order"

    payment_config&.pix_key.presence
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

  attribute :address do |object, params|
    result = OrderAddressSerializer.new(object.order_address).serializable_hash
    result[:data][:attributes].merge!(latitude: nil, longitude: nil) if params && params[:anonymous] && result[:data]
    result
  end

  # Em lista (painel, carga inicial) a loja é a mesma em todos os pedidos e o serializador dela é caro
  # (horários, faixas de cobrança, imagem). Com `shop_cache` ele roda uma vez por loja, não uma vez por pedido.
  attribute :shop do |object, params|
    cache = params&.fetch(:shop_cache, nil)
    shop_params = { public: !params&.fetch(:staff, false) }
    next ReducedShopSerializer.new(object.shop, params: shop_params) if cache.nil?

    cache[object.shop_id] ||= ReducedShopSerializer.new(object.shop, params: shop_params).serializable_hash
  end

  attribute :customer do |object, params|
    if params && params[:anonymous]
      name = object.customer&.name || object.customer_name || "Cliente PDV"
      phone = OrderSerializer.mask_phone(object.customer&.cellphone || object.customer_phone)
      { data: { id: nil, type: "customer", attributes: { id: nil, name: name, cellphone: phone, email: nil } } }
    elsif object.customer.present?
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
