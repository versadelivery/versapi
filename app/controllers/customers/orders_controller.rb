class Customers::OrdersController < CustomersController
  def create
    result = Orders::Organizers::Create.call(
      customer: current_customer,
      params: order_params
    )

    if result.success?
      render json: { message: "Pedido criado com sucesso", order_id: result.order.id }, status: :created
      # render json: OrderSerializer.new(result.order), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def index
    orders = Order.where(customer_id: current_customer.id)
    render json: OrderSerializer.new(orders)
  end

  private

  def order_params
    params.require(:order).permit(
      :shop_id,
      :withdrawal,
      :payment_method,
      address: [
        :address,
        :neighborhood,
        :shop_delivery_neighborhood_id,
        :complement,
        :reference
      ],
      items: [
        :catalog_item_id,
        :quantity,
        :observation,
        extras_ids: [],
        prepare_methods_ids: [],
        steps: [
          :catalog_item_step_id,
          :catalog_item_step_option_id
        ]
      ]
    )
  end
end
