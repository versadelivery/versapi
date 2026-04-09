class CustomerOrdersChannel < ApplicationCable::Channel
  def subscribed
    if current_actor.is_a?(Customer)
      stream_from "customer_orders_#{current_actor.id}"
      load_initial_data
    else
      reject
    end
  end

  def unsubscribed
    # Implementar a lógica ainda
  end

  private

  def load_initial_data
    orders = Order.where(customer_id: current_actor.id).order(created_at: :desc).with_broadcast_includes

    transmit({
      event: "initial_customer_orders_data",
      data: OrderSerializer.new(orders)
    })
  end
end
