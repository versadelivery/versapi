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
    orders = Order.where(shop_id: current_shop.id).operational.order(created_at: :desc)
    render json: OrderSerializer.new(orders)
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

  # PDV: o endereço de entrega entra no caderno de endereços do cliente
  def remember_customer_address(order)
    return unless current_user.present?

    Customers::Interactors::RememberAddress.call(
      order: order, address: order_params[:address], set_default: order_params[:set_default_address]
    )
  end

  def find_customer_if_provided
    # Para pedidos do PDV: se telefone for fornecido, tenta localizar ou criar o cliente
    phone = order_params[:customer_phone]
    return nil unless phone.present?

    normalized_phone = phone.to_s.gsub(/\D/, "")
    incoming_name = order_params[:customer_name].presence

    # Tenta encontrar por telefone, depois pelo email temporário (caso o telefone esteja em formato diferente)
    customer = Customer.find_by(cellphone: normalized_phone)
    customer ||= Customer.find_by(email: "#{normalized_phone}@temp.com")

    if customer
      if incoming_name.present? && customer.name.blank?
        customer.update_column(:name, incoming_name)
      end
      return customer
    end

    return nil unless incoming_name.present?

    begin
      Customer.create!(
        cellphone: normalized_phone,
        name: incoming_name,
        email: "#{normalized_phone}@temp.com",
        password: SecureRandom.hex(16)
      )
    rescue ActiveRecord::RecordInvalid
      # Criado concorrentemente ou já existe com dados ligeiramente diferentes — busca novamente
      Customer.find_by(cellphone: normalized_phone) ||
        Customer.find_by(email: "#{normalized_phone}@temp.com")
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
      :customer_name,
      :customer_phone,
      :coupon_code,
      :table_session_id,
      :observation,
      :set_default_address,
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
      :withdrawal,
      :total,
      :delivery_person,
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
      :paid_at,
      :observation,
      :cancellation_reason_type,
      :cancellation_reason,
      :delivery_person_user_id,
      :delivery_person
    )
  end
end
