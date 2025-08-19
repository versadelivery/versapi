class OrderAdminChannel < ApplicationCable::Channel
  def subscribed
    if current_actor.is_a?(User)
      stream_from "order_admin_#{current_actor.shop_id}"
      load_initial_data
    else
      reject
    end
  end

  def receive(data)
    case data["event"]
    when "update_order"
      params = data["data"] || {}

      result = Orders::Organizers::Update.call(
        params: params,
        order_id: params["id"]
      )

      if result.success?
        updated_orders = Order.where(shop_id: current_actor.shop_id)
        transmit({
          event: "order_updated",
          data: OrderSerializer.new(updated_orders)
        })
      else
        transmit({
          event: "error",
          message: "Erro ao atualizar pedido: #{result.message}"
        })
      end
    end
  rescue StandardError => e
    transmit({
      event: "error",
      message: "Erro interno: #{e.message}"
    })
  end

  private

  def load_initial_data
    transmit({
      event: "initial_order_admin_data",
      data: OrderSerializer.new(Order.where(shop_id: current_actor.shop_id))
    })
  end
end