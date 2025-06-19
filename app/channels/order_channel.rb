class OrderChannel < ApplicationCable::Channel
  def subscribed
    order_id = params[:order_id]

    order = Order.find_by(id: order_id, customer_id: current_customer.id)

    if order.nil?
      reject  # Desconecta o socket se o pedido não for do usuário
    else
      stream_from "order_#{order.id}"
      load_initial_data(order)
    end
  end

  def unsubscribed
    # Any cleanup needed when channel is unsubscribed
  end

  private

  def load_initial_data(order)
    transmit({
      event: "initial_order_data",
      data: OrderSerializer.new(order)
    })
  end
end
