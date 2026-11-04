class AdminCustomersController < ApplicationController
  before_action :set_customer, only: [ :show, :update, :toggle_block ]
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

    render json: CustomerSerializer.new(customers, params: { shop_id: current_shop.id })
  end

  def show
    orders = @customer.orders.where(shop_id: current_shop.id).order(created_at: :desc)

    render json: {
      customer: CustomerSerializer.new(@customer, params: { shop_id: current_shop.id }),
      orders: OrderSummarySerializer.new(orders)
    }
  end

  def create
    result = Customers::Interactors::AdminCreate.call(params: customer_params, shop: current_shop)

    if result.success?
      render json: CustomerSerializer.new(result.customer, params: { shop_id: current_shop.id }), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def update
    result = Customers::Interactors::AdminUpdate.call(
      customer_id: @customer.id,
      params: customer_params
    )

    if result.success?
      render json: CustomerSerializer.new(result.customer, params: { shop_id: current_shop.id })
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def toggle_block
    @customer.update!(blocked: params[:blocked])
    render json: CustomerSerializer.new(@customer, params: { shop_id: current_shop.id })
  end

  private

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
    params.require(:customer).permit(:name, :email, :cellphone, :blocked)
  end
end
