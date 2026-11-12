class AdminCustomersController < ApplicationController
  before_action :set_customer, only: [ :show, :update, :toggle_block, :addresses, :create_address, :update_address, :destroy_address ]
  before_action :require_own_customer, only: [ :update ]

  def index
    customers = shop_customers.distinct.order(name: :asc)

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
    address_map = customers && CustomerAddress.for_shop(current_shop).where(customer_id: customers.map(&:id)).ordered.group_by(&:customer_id)
    { shop_id: current_shop.id, with_last_address: with_last_address, with_default_address: true, address_map: address_map }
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
    Customer
      .where(id: Customer.joins(:orders).where(orders: { shop_id: current_shop.id }).select(:id))
      .or(Customer.where(created_by_shop_id: current_shop.id))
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
