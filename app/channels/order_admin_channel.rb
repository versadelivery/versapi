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
      result = Orders::Organizers::Update.call(
        params: data["data"],
        order_id: data["data"]["id"]
      )
      
      unless result.success?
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