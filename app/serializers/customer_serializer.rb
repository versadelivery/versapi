class CustomerSerializer < ApplicationSerializer
  attributes :id, :name, :cellphone, :blocked, :created_at

  # e-mail provisório (cliente criado só com telefone) não é e-mail de verdade: não aparece nas telas
  attribute(:email) { |object| object.temp_email? ? nil : object.email }

  attribute :orders_count do |object, params|
    if params[:orders_counts]
      params[:orders_counts][object.id] || 0
    elsif params[:shop_id]
      object.orders.where(shop_id: params[:shop_id]).count
    else
      0
    end
  end

  # só quando pedido (PDV): último endereço de entrega do cliente nesta loja
  attribute :last_address do |object, params|
    next nil unless params[:shop_id] && params[:with_last_address]

    # endereço padrão do caderno de endereços do grupo tem prioridade sobre o do último pedido
    saved = if params[:address_map]
      params[:address_map][object.id]&.first
    else
      CustomerAddress.where(customer_id: object.id, group_id: object.group_id).ordered.first
    end
    next CustomerAddressSerializer.new(saved).serializable_hash[:data][:attributes].except(:id, :is_default) if saved

    address = if params[:last_order_addresses]
      params[:last_order_addresses][object.id]
    else
      object.orders.where(shop_id: params[:shop_id], withdrawal: false)
            .where.not(status: :cancelled)
            .joins(:order_address).includes(:order_address)
            .order(created_at: :desc).first&.order_address
    end
    next nil unless address

    {
      address: address.address,
      number: address.number,
      neighborhood: address.neighborhood,
      shop_delivery_neighborhood_id: address.shop_delivery_neighborhood_id,
      complement: address.complement,
      reference: address.reference,
      latitude: address.latitude&.to_f,
      longitude: address.longitude&.to_f
    }
  end

  # só no PDV: endereços salvos do cliente no grupo (padrão primeiro)
  attribute :addresses do |object, params|
    next nil unless params[:shop_id] && params[:with_last_address]

    addresses = params[:address_map] ? params[:address_map][object.id].to_a.first(10) : CustomerAddress.where(customer_id: object.id, group_id: object.group_id).ordered.limit(10)
    CustomerAddressSerializer.new(addresses).serializable_hash[:data].map { |row| row[:attributes].merge(id: row[:id].to_i) }
  end

  # cadastro do cliente no admin: endereço padrão do grupo (o mesmo caderno do PDV e do checkout)
  attribute :default_address do |object, params|
    next nil unless params[:shop_id] && params[:with_default_address]

    records = params[:address_map] ? params[:address_map][object.id] : CustomerAddress.where(customer_id: object.id, group_id: object.group_id).ordered.limit(1)
    record = records&.first
    next nil unless record

    CustomerAddressSerializer.new(record).serializable_hash[:data][:attributes].merge(id: record.id)
  end

  # a loja so edita quem ela mesma cadastrou (ver AdminCustomersController#require_own_customer)
  attribute :editable do |object, params|
    next nil unless params[:shop_id]

    object.created_by_shop_id == params[:shop_id]
  end

  attribute :store_credit_summary do |object, params|
    next nil unless params[:shop_id]

    if params[:store_credit_rows]
      rows = params[:store_credit_rows][object.id]
      open_sum, open_count, oldest, latest = rows[true] || [ 0, 0, nil, nil ]
      paid_sum, paid_count = rows[false] || [ 0, 0 ]
      next {
        outstanding_amount: open_sum.to_f.round(2),
        open_orders_count: open_count,
        paid_amount: paid_sum.to_f.round(2),
        paid_orders_count: paid_count,
        oldest_open_order_at: oldest,
        last_open_order_at: latest
      }
    end

    scope = object.orders.where(shop_id: params[:shop_id], payment_method: :store_credit).where.not(status: :cancelled)
    open_scope = scope.where(paid_at: nil)
    paid_scope = scope.where.not(paid_at: nil)

    {
      outstanding_amount: open_scope.sum(:total_price).to_f.round(2),
      open_orders_count: open_scope.count,
      paid_amount: paid_scope.sum(:total_price).to_f.round(2),
      paid_orders_count: paid_scope.count,
      oldest_open_order_at: open_scope.minimum(:created_at),
      last_open_order_at: open_scope.maximum(:created_at)
    }
  end
end
