class OrderAdminChannel < ApplicationCable::Channel
  def subscribed
    if current_actor.is_a?(User)
      stream_from "order_admin_#{current_actor.shop_id}"
      # A lista inicial já vem pela API (GET /orders). Quem só quer os eventos passa `initial: "none"`: a carga
      # inicial roda antes da confirmação da assinatura e atrasava a conexão ficar "ao vivo".
      load_initial_data unless params[:initial] == "none"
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
        order_id: params[:id],
        shop_id: current_actor.shop_id
      )

      unless result.success?
        transmit({ event: "error", message: "Erro ao atualizar pedido: #{result.message}" })
      end
    when "edit_order"
      params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Edit.call(
        params: params,
        order_id: params[:id],
        shop_id: current_actor.shop_id
      )

      unless result.success?
        transmit({ event: "error", message: "Erro ao editar pedido: #{result.message}" })
      end
    when "cancel_order"
      params = (data["data"] || {}).deep_symbolize_keys

      # Mapear motivo de cancelamento para o enum
      cancellation_reason_type = case params[:cancellation_reason_type].to_s
      when "client_requested" then 0
      when "payment_rejected" then 1
      when "out_of_stock" then 2
      when "delivery_unavailable" then 3
      when "other" then 4
      when "address_not_found" then 5
      when "customer_absent" then 6
      when "customer_refused" then 7
      when "delivery_area_unsafe" then 8
      when "delivery_refused_no_payment" then 9
      else 0
      end

      result = Orders::Organizers::Update.call(
        params: {
          status: "cancelled",
          cancellation_reason: params[:cancellation_reason],
          cancellation_reason_type: cancellation_reason_type
        },
        order_id: params[:id],
        shop_id: current_actor.shop_id
      )

      unless result.success?
        transmit({ event: "error", message: "Erro ao cancelar pedido: #{result.message}" })
      end
    when "left_for_delivery"
      params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Update.call(
        params: {
          status: "left_for_delivery",
          left_for_delivery_at: Time.current
        },
        order_id: params[:id],
        shop_id: current_actor.shop_id
      )

      unless result.success?
        transmit({ event: "error", message: "Erro ao marcar como saiu para entrega: #{result.message}" })
      end
    when "delivered"
      params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Update.call(
        params: {
          status: "delivered",
          delivered_at: Time.current
        },
        order_id: params[:id],
        shop_id: current_actor.shop_id
      )

      unless result.success?
        transmit({ event: "error", message: "Erro ao marcar como entregue: #{result.message}" })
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
      data: OrderSerializer.board(
        Order.where(shop_id: current_actor.shop_id).operational.with_broadcast_includes
      )
    })
  end
end
