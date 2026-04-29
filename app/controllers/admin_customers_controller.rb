class AdminCustomersController < ApplicationController
  def index
    with_orders = Customer
      .joins(:orders)
      .where(orders: { shop_id: current_shop.id })

    created_by_shop = Customer
      .where(created_by_shop_id: current_shop.id)

    customers = Customer
      .where(id: with_orders.select(:id))
      .or(Customer.where(id: created_by_shop.select(:id)))
      .distinct
      .order(name: :asc)

    if params[:search].present?
      search = "%#{params[:search]}%"
      customers = customers.where("customers.name ILIKE :q OR customers.cellphone ILIKE :q", q: search)
    end

    render json: CustomerSerializer.new(customers, params: { shop_id: current_shop.id })
  end

  def show
    customer = Customer.find(params[:id])
    orders = customer.orders.where(shop_id: current_shop.id).order(created_at: :desc)

    render json: {
      customer: CustomerSerializer.new(customer, params: { shop_id: current_shop.id }),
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
      customer_id: params[:id],
      params: customer_params
    )

    if result.success?
      render json: CustomerSerializer.new(result.customer, params: { shop_id: current_shop.id })
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def toggle_block
    customer = Customer.find(params[:id])
    customer.update!(blocked: params[:blocked])
    render json: CustomerSerializer.new(customer, params: { shop_id: current_shop.id })
  end

  private

  def customer_params
    params.require(:customer).permit(:name, :email, :cellphone, :blocked)
  end
end
