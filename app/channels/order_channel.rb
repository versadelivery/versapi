class OrderChannel < ApplicationCable::Channel
  def subscribed
    # Só cliente: um usuário da loja com o mesmo id numérico não pode assinar o pedido dele
    order = current_actor.is_a?(Customer) && Order.find_by(id: params[:id], customer_id: current_actor.id)

    if !order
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
