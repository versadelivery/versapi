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
      params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Update.call(
        params: params,
        order_id: params[:id]
      )

      if result.success?
        updated_orders = Order.where(shop_id: current_actor.shop_id).operational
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
    when "edit_order"
      params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Edit.call(
        params: params,
        order_id: params[:id]
      )

      if result.success?
        updated_orders = Order.where(shop_id: current_actor.shop_id).operational
        transmit({
          event: "order_updated",
          data: OrderSerializer.new(updated_orders)
        })
      else
        transmit({
          event: "error",
          message: "Erro ao editar pedido: #{result.message}"
        })
      end
    when "cancel_order"
      params = (data["data"] || {}).deep_symbolize_keys

      # Mapear motivo de cancelamento para o enum
      cancellation_reason_type = case params[:cancellation_reason_type].to_s
      when "client_requested"
        0
      when "payment_rejected"
        1
      when "out_of_stock"
        2
      when "delivery_unavailable"
        3
      when "other"
        4
      else
        0 # default
      end

      result = Orders::Organizers::Update.call(
        params: {
          status: "cancelled",
          cancellation_reason: params[:cancellation_reason],
          cancellation_reason_type: cancellation_reason_type
        },
        order_id: params[:id]
      )

      if result.success?
        updated_orders = Order.where(shop_id: current_actor.shop_id).operational
        transmit({
          event: "order_updated",
          data: OrderSerializer.new(updated_orders)
        })
      else
        transmit({
          event: "error",
          message: "Erro ao cancelar pedido: #{result.message}"
        })
      end
    when "left_for_delivery"
      params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Update.call(
        params: {
          status: "left_for_delivery",
          left_for_delivery_at: Time.current
        },
        order_id: params[:id]
      )

      if result.success?
        updated_orders = Order.where(shop_id: current_actor.shop_id).operational
        transmit({
          event: "order_updated",
          data: OrderSerializer.new(updated_orders)
        })
      else
        transmit({
          event: "error",
          message: "Erro ao marcar como saiu para entrega: #{result.message}"
        })
      end
    when "delivered"
      params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Update.call(
        params: {
          status: "delivered",
          delivered_at: Time.current
        },
        order_id: params[:id]
      )

      if result.success?
        updated_orders = Order.where(shop_id: current_actor.shop_id).operational
        transmit({
          event: "order_updated",
          data: OrderSerializer.new(updated_orders)
        })
      else
        transmit({
          event: "error",
          message: "Erro ao marcar como entregue: #{result.message}"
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
      data: OrderSerializer.new(Order.where(shop_id: current_actor.shop_id).operational)
    })
  end
end
