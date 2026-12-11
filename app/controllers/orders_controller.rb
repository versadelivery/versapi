class OrdersController < ApplicationController
  skip_before_action :authenticate_request!, only: [ :create, :show ]
  before_action :authenticate_if_present!, only: [ :create, :show ]

  def create
    result = Orders::Organizers::Create.call(
      customer: find_customer_if_provided,
      shop: resolve_shop,
      params: order_params,
      created_by_user_id: current_user&.id
    )

    if result.success?
      OrderPrintJobs::EnqueueAutomatic.call(result.order)
      remember_customer_address(result.order)
      render json: order_created_response(result.order), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def index
    # Sem o includes cada pedido refazia dezenas de consultas (N+1); `summary=true` é o mesmo formato enxuto
    # do painel em tempo real (sem expandir o catálogo inteiro de cada item).
    orders = Order.where(shop_id: current_shop.id).operational.with_broadcast_includes.order(created_at: :desc)
    render json: OrderSerializer.board(orders, summary: params[:summary] == "true")
  end

  def show
    order = if current_user.present?
              Order.find_by(id: params[:id], shop_id: current_shop.id)
    else
              Order.find_by(id: params[:id])
    end

    if order
      render json: OrderSerializer.new(order)
    else
      render json: { error: "Pedido não encontrado" }, status: :not_found
    end
  end

  def update
    result = Orders::Organizers::Update.call(
      params: order_update_params.to_h.deep_symbolize_keys,
      order_id: params[:id],
      shop_id: current_shop.id
    )

    if result.success?
      render json: { message: "Pedido atualizado com sucesso", order: OrderSerializer.new(result.order) }
    elsif result.message == "Order not found"
      render json: { error: "Pedido não encontrado" }, status: :not_found
    else
      render json: { error: result.message }, status: :unprocessable_entity
    end
  end

  # Agendados: o lojista aceita (fica confirmado) ou libera antes do horário (vira pedido normal)
  def confirm_scheduled
    run_scheduled_action(Orders::Interactors::ConfirmScheduled)
  end

  def release_scheduled
    run_scheduled_action(Orders::Interactors::ReleaseScheduled)
  end

  def edit
    result = Orders::Organizers::Edit.call(
      order_id: params[:id],
      shop_id: current_shop.id,
      params: order_edit_params
    )

    if result.success?
      render json: { message: "Pedido atualizado com sucesso", order: OrderSerializer.new(result.order) }
    elsif result.message == "Order not found"
      render json: { error: "Pedido não encontrado" }, status: :not_found
    else
      render json: { error: result.message }, status: :unprocessable_entity
    end
  end

  private

  def order_created_response(order)
    response = { message: "Pedido criado com sucesso", order_id: order.id }
    if order.asaas_pix?
      response[:pix_code] = order.asaas_pix_code
      response[:pix_expires_at] = order.asaas_pix_expires_at
    end
    response
  end

  # O endereço de entrega entra no caderno de endereços do cliente, o mesmo que o PDV consulta
  def remember_customer_address(order)
    Customers::Interactors::RememberAddress.call(
      order: order,
      address: order_params[:address],
      set_default: current_user.present? && order_params[:set_default_address]
    )
  end

  # Site e PDV acham ou criam o cliente do mesmo jeito (mesmo cadastro, telefone só com dígitos)
  def find_customer_if_provided
    return nil if order_params[:customer_phone].blank?

    Customers::Interactors::FindOrCreateByPhone.call(
      phone: order_params[:customer_phone],
      name: order_params[:customer_name],
      shop: current_user&.shop
    ).customer
  end

  def run_scheduled_action(interactor)
    order = Order.find_by(id: params[:id], shop_id: current_shop.id)
    return render json: { error: "Pedido não encontrado" }, status: :not_found unless order

    result = interactor.call(order: order)
    if result.success?
      render json: { message: "Pedido atualizado com sucesso", order: OrderSerializer.new(order.reload) }
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def resolve_shop
    if current_user.present?
      current_user.shop
    else
      Shop.find(order_params[:shop_id])
    end
  end

  def order_params
    permitted = params.require(:order).permit(
      :shop_id,
      :withdrawal,
      :payment_method,
      :change_for,
      :customer_name,
      :customer_phone,
      :coupon_code,
      :table_session_id,
      :observation,
      :set_default_address,
      :scheduled_for,
      :delivered,
      :paid,
      payments: [ :payment_method, :amount ],
      address: [
        :address,
        :number,
        :neighborhood,
        :shop_delivery_neighborhood_id,
        :complement,
        :reference,
        :latitude,
        :longitude
      ],
      items: [
        :catalog_item_id,
        :quantity,
        :observation,
        :weight,
        *(current_user ? [ :weight_confirmed ] : []),
        extras_ids: [],
        prepare_methods_ids: [],
        selected_shared_complements_ids: [],
        steps: [
          :catalog_item_step_id,
          :catalog_item_step_option_id
        ]
      ]
    )
    if permitted[:cancellation_reason_type].present? && !Order.cancellation_reason_types.key?(permitted[:cancellation_reason_type].to_s)
      permitted[:cancellation_reason_type] = "other"
    end
    permitted
  end

  def order_edit_params
    steps = [ :catalog_item_step_id, :catalog_item_step_option_id ]
    params.require(:order).permit(
      :payment_method,
      :change_for,
      :withdrawal,
      :total,
      :paid_at,
      :delivery_person,
      payments: [ :payment_method, :amount ],
      removed_item_ids: [],
      customer: [ :name, :phone ],
      address: [ :address, :number, :neighborhood, :complement, :reference ],
      shop: [ :name, :phone ],
      items: [ :id, :quantity, :price, :weight, :weight_confirmed, :observation, { extras_ids: [], prepare_methods_ids: [], steps: steps } ],
      new_items: [
        :catalog_item_id, :quantity, :price, :observation, :weight, :weight_confirmed,
        { extras_ids: [], prepare_methods_ids: [], selected_shared_complements_ids: [], steps: steps }
      ]
    ).to_h.deep_symbolize_keys
  end

  def order_update_params
    params.require(:order).permit(
      :status,
      :payment_method,
      :change_for,
      :paid_at,
      :observation,
      :cancellation_reason_type,
      :cancellation_reason,
      :delivery_person_user_id,
      :delivery_person,
      payments: [ :payment_method, :amount ]
    )
  end
end
