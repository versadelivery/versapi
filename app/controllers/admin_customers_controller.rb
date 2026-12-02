class AdminCustomersController < ApplicationController
  before_action :set_customer, only: [ :show, :update, :toggle_block, :addresses, :create_address, :update_address, :destroy_address ]
  before_action :require_own_customer, only: [ :update ]

  def index
    customers = shop_customers.order(name: :asc)

    if params[:search].present?
      search = params[:search].to_s
      sql = "customers.name ILIKE :q OR customers.cellphone ILIKE :q"
      binds = { q: "%#{Customer.sanitize_sql_like(search)}%" }

      # celular e salvo so com digitos: "(85) 99152" precisa casar com "8599152..."
      digits = search.gsub(/\D/, "")
      if digits.present? && search !~ /[[:alpha:]]/
        sql += " OR customers.cellphone LIKE :d"
        binds[:d] = "%#{digits}%"
      end

      customers = customers.where(sql, binds)
    end

    with_last_address = params[:with_last_address].present?
    customers = customers.limit(20) if with_last_address

    render json: CustomerSerializer.new(customers, params: serializer_params(with_last_address: with_last_address, customers: customers))
  end

  def show
    orders = @customer.orders.where(shop_id: current_shop.id).order(created_at: :desc)

    render json: {
      customer: CustomerSerializer.new(@customer, params: serializer_params),
      orders: OrderSummarySerializer.new(orders)
    }
  end

  def create
    result = Customers::Interactors::AdminCreate.call(params: customer_params, shop: current_shop)

    if result.success?
      render json: CustomerSerializer.new(result.customer, params: serializer_params), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def update
    result = Customers::Interactors::AdminUpdate.call(
      customer_id: @customer.id,
      params: customer_params,
      shop: current_shop
    )

    if result.success?
      render json: CustomerSerializer.new(result.customer, params: serializer_params)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def toggle_block
    @customer.update!(blocked: params[:blocked])
    render json: CustomerSerializer.new(@customer, params: { shop_id: current_shop.id })
  end

  # Endereços do cliente nesta loja (padrão primeiro)
  def addresses
    render json: CustomerAddressSerializer.new(customer_addresses.ordered)
  end

  def create_address
    attrs = address_params
    address = CustomerAddress.find_same(customer: @customer, shop: current_shop, address: attrs[:address],
                                        number: attrs[:number], neighborhood: attrs[:neighborhood]) ||
              CustomerAddress.new(customer: @customer, shop: current_shop)
    address.assign_attributes(attrs)

    if address.save
      render json: CustomerAddressSerializer.new(address), status: :created
    else
      render json: { error: address.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  def update_address
    address = customer_addresses.find_by(id: params[:address_id])
    return render json: { error: "Endereço não encontrado" }, status: :not_found unless address

    if address.update(address_params)
      render json: CustomerAddressSerializer.new(address)
    else
      render json: { error: address.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  def destroy_address
    address = customer_addresses.find_by(id: params[:address_id])
    return render json: { error: "Endereço não encontrado" }, status: :not_found unless address

    address.destroy!
    head :no_content
  end

  private

  # default_address: endereço padrão da loja no cadastro (uma consulta só para a lista inteira)
  def serializer_params(with_last_address: false, customers: nil)
    params = { shop_id: current_shop.id, with_last_address: with_last_address, with_default_address: true }
    return params unless customers

    # Lista: tudo em lote (uma consulta por tipo de dado) em vez de várias consultas por cliente
    ids = customers.map(&:id)
    address_map = CustomerAddress.for_shop(current_shop).where(customer_id: ids).ordered.group_by(&:customer_id)
    params.merge(
      address_map: address_map,
      orders_counts: Order.where(shop_id: current_shop.id, customer_id: ids).group(:customer_id).count,
      store_credit_rows: store_credit_rows(ids),
      last_order_addresses: with_last_address ? last_order_addresses(ids - address_map.keys) : nil
    )
  end

  # Fiado por cliente em uma consulta: { customer_id => { true => [soma, qtd, mais antigo, mais recente], false => [...] } }, true = em aberto
  def store_credit_rows(ids)
    Order.where(shop_id: current_shop.id, customer_id: ids, payment_method: :store_credit).where.not(status: :cancelled)
         .group(:customer_id, Arel.sql("orders.paid_at IS NULL"))
         .pluck(:customer_id, Arel.sql("orders.paid_at IS NULL"), Arel.sql("SUM(orders.total_price)"), Arel.sql("COUNT(*)"), Arel.sql("MIN(orders.created_at)"), Arel.sql("MAX(orders.created_at)"))
         .each_with_object(Hash.new { |h, k| h[k] = {} }) { |(cid, open, sum, count, min, max), h| h[cid][open] = [ sum, count, min, max ] }
  end

  # Endereço do último pedido de entrega não cancelado, só de quem não tem endereço salvo: { customer_id => OrderAddress }
  def last_order_addresses(ids)
    return {} if ids.empty?

    order_ids = Order.where(shop_id: current_shop.id, customer_id: ids, withdrawal: false)
                     .where.not(status: :cancelled)
                     .where("EXISTS (SELECT 1 FROM order_addresses WHERE order_addresses.order_id = orders.id)")
                     .select("DISTINCT ON (orders.customer_id) orders.id, orders.customer_id")
                     .order("orders.customer_id, orders.created_at DESC").map { |o| [ o.customer_id, o.id ] }.to_h
    addresses = OrderAddress.where(order_id: order_ids.values).index_by(&:order_id)
    order_ids.transform_values { |order_id| addresses[order_id] }
  end

  def customer_addresses
    CustomerAddress.for_shop(current_shop).where(customer_id: @customer.id)
  end

  def address_params
    params.require(:address).permit(:address, :number, :neighborhood, :shop_delivery_neighborhood_id,
                                    :complement, :reference, :latitude, :longitude, :is_default)
  end

  # Clientes sao contas globais: a loja so enxerga/altera quem pediu nela ou quem ela cadastrou.
  def shop_customers
    # EXISTS (em vez de IN + JOIN) usa o índice orders(shop_id, customer_id) e só é avaliado nos clientes que já passaram do filtro de busca
    Customer.where(
      "customers.created_by_shop_id = :shop OR EXISTS (SELECT 1 FROM orders WHERE orders.customer_id = customers.id AND orders.shop_id = :shop)",
      shop: current_shop.id
    )
  end

  def set_customer
    @customer = shop_customers.find_by(id: params[:id])
    render json: { error: "Cliente não encontrado" }, status: :not_found if @customer.nil?
  end

  # Quem se cadastrou sozinho (ou em outra loja) e dono do proprio e-mail/celular: a loja nao reescreve.
  def require_own_customer
    return if @customer.created_by_shop_id == current_shop.id

    render json: { error: "Só é possível editar clientes cadastrados pela sua loja" }, status: :forbidden
  end

  def customer_params
    params.require(:customer).permit(:name, :email, :cellphone, :blocked,
                                     address: %i[id address number neighborhood complement reference])
  end
end
