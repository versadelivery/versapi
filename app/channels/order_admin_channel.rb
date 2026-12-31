class OrderAdminChannel < ApplicationCable::Channel
  def subscribed
    shop = resolve_target_shop
    # Mesma regra da leitura REST (GET /orders): acesso à loja + permissão orders.view + loja aprovada e não bloqueada
    if current_actor.is_a?(User) &&
       shop.present? &&
       current_actor.can?("orders.view", shop: shop) &&
       shop.approved? &&
       !shop.blocked?
      @shop_id = shop.id

      if params[:initial] == "none"
        stream_from "order_admin_v2_#{@shop_id}"
      else
        stream_from Orders::BroadcastLegacyAdminJob.stream_for(@shop_id)
        load_initial_data
      end
    else
      reject
    end
  end

  def receive(data)
    # Mesma regra da API REST (PATCH /orders): só quem gerencia pedidos naquela loja aprovada e não bloqueada
    user = current_actor.is_a?(User) ? current_actor.reload : nil
    shop = Shop.find_by(id: @shop_id)
    unless user && shop && user.can?("orders.manage", shop: shop) && shop.approved? && !shop.blocked?
      transmit({ event: "error", message: "Acesso negado" })
      return
    end

    case data["event"]
    when "update_order"
      order_params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Update.call(
        params: order_params,
        order_id: order_params[:id],
        shop_id: shop.id
      )

      unless result.success?
        transmit({ event: "error", message: "Erro ao atualizar pedido: #{result.message}" })
      end
    when "edit_order"
      order_params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Edit.call(
        params: order_params,
        order_id: order_params[:id],
        shop_id: shop.id
      )

      unless result.success?
        transmit({ event: "error", message: "Erro ao editar pedido: #{result.message}" })
      end
    when "cancel_order"
      order_params = (data["data"] || {}).deep_symbolize_keys

      cancellation_reason_type = case order_params[:cancellation_reason_type].to_s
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

      result = Audited.audit_class.as_user(user) do
        Orders::Organizers::Update.call(
          params: {
            status: "cancelled",
            cancellation_reason: order_params[:cancellation_reason],
            cancellation_reason_type: cancellation_reason_type
          },
          order_id: order_params[:id],
          shop_id: shop.id
        )
      end

      unless result.success?
        transmit({ event: "error", message: "Erro ao cancelar pedido: #{result.message}" })
      end
    when "left_for_delivery"
      order_params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Update.call(
        params: {
          status: "left_for_delivery",
          left_for_delivery_at: Time.current
        },
        order_id: order_params[:id],
        shop_id: shop.id
      )

      unless result.success?
        transmit({ event: "error", message: "Erro ao marcar como saiu para entrega: #{result.message}" })
      end
    when "delivered"
      order_params = (data["data"] || {}).deep_symbolize_keys

      result = Orders::Organizers::Update.call(
        params: {
          status: "delivered",
          delivered_at: Time.current
        },
        order_id: order_params[:id],
        shop_id: shop.id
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

  def resolve_target_shop
    return nil unless current_actor.is_a?(User)

    if params[:shop_id].present?
      shop = Shop.find_by(id: params[:shop_id])
      shop if shop && current_actor.can_access_shop?(shop)
    else
      current_actor.default_accessible_shop
    end
  end

  def load_initial_data
    transmit({
      event: "initial_order_admin_data",
      data: OrderSerializer.board(
        Order.where(shop_id: @shop_id).operational.with_broadcast_includes
      )
    })
  end
end
