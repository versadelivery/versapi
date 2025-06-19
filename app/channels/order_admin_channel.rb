class OrderAdminChannel < ApplicationCable::Channel
  def subscribed
    if current_actor.is_a?(User)
      stream_from "order_admin_#{current_actor.shop_id}"
      load_initial_data
    else
      reject
    end
  end

  private

  def load_initial_data
    transmit({
      event: "initial_order_admin_data",
      data: OrderSerializer.new(Order.where(shop_id: current_actor.shop_id))
    })
  end
end