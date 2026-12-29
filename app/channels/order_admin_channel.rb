class OrderAdminChannel < ApplicationCable::Channel
  def subscribed
    # Mesma regra da leitura REST (GET /orders): os eventos levam dados de cliente
    if current_actor.is_a?(User) && current_actor.can?("orders.view") && current_actor.shop.approved?
      # Clientes novos (web e app atuais) passam `initial: "none"`: a lista inicial vem pela API (GET /orders) e
      # eles só querem os eventos de um pedido (v2). A carga inicial rodava antes da confirmação da assinatura e
      # atrasava a conexão ficar "ao vivo". Clientes antigos não passam o parâmetro e seguem como sempre: lista
      # inicial pelo socket e a lista inteira a cada alteração (stream legado, alimentado por um job).
      if params[:initial] == "none"
        stream_from "order_admin_v2_#{current_actor.shop_id}"
      else
        stream_from Orders::BroadcastLegacyAdminJob.stream_for(current_actor.shop_id)
        load_initial_data
      end
    else
      reject
    end
  end

  def receive(data)
    # Mesma regra da API REST (PATCH /orders): só quem gerencia pedidos, de loja aprovada
    user = current_actor.is_a?(User) ? current_actor.reload : nil
    unless user&.can?("orders.manage") && user.shop.approved?
      transmit({ event: "error", message: "Acesso negado" })
      return
    end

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

      result = Audited.audit_class.as_user(current_actor) do
        Orders::Organizers::Update.call(
          params: {
            status: "cancelled",
            cancellation_reason: params[:cancellation_reason],
            cancellation_reason_type: cancellation_reason_type
          },
          order_id: params[:id],
          shop_id: current_actor.shop_id
        )
      end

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
