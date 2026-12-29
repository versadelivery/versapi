class Customers::OrdersController < CustomersController
  skip_before_action :authenticate_request!, only: [ :by_phone, :last_order_info ]
  # Consultas por telefone sem login: limite por IP contra varredura de números
  rate_limit to: 30, within: 1.minute, only: [ :by_phone, :last_order_info ]

  def create
    result = Orders::Organizers::Create.call(
      customer: current_customer,
      params: order_params
    )

    if result.success?
      OrderPrintJobs::EnqueueAutomatic.call(result.order)
      Customers::Interactors::RememberAddress.call(order: result.order, address: order_params[:address])
      render json: order_created_response(result.order), status: :created
    else
      render json: { error: result.error, **result.error_details.to_h }, status: :unprocessable_entity
    end
  end

  def index
    orders = Order.where(customer_id: current_customer.id)
    render json: OrderSerializer.new(orders)
  end

  # Endereço para pré-preencher o checkout: o mesmo caderno de endereços que o PDV usa (padrão primeiro),
  # com o último pedido de entrega como alternativa para quem ainda não tem endereço salvo.
  def last_order_info
    phone = params[:phone]
    normalized_phone = phone.to_s.gsub(/\D/, "")
    return render json: { error: "Telefone obrigatório" }, status: :bad_request if normalized_phone.length < 8
    # Sem a loja, o endereço sairia do histórico de outras lojas
    return render json: {} if params[:shop_id].blank?

    order = Order.where("REPLACE(REPLACE(REPLACE(REPLACE(customer_phone, ' ', ''), '-', ''), '(', ''), ')', '') = ?", normalized_phone)
                 .where(shop_id: params[:shop_id], withdrawal: false)
                 .where.not(status: :cancelled)
                 .order(created_at: :desc)
                 .includes(:order_address)
                 .first

    saved = saved_address_for(normalized_phone)
    return render json: {} unless order || saved

    address = saved || order&.order_address
    render json: {
      customer_name: order&.customer_name || Customer.find_by(cellphone: normalized_phone)&.name,
      customer_phone: order&.customer_phone || normalized_phone,
      address: address ? {
        address: address.address,
        number: address.number,
        neighborhood: address.neighborhood,
        shop_delivery_neighborhood_id: address.shop_delivery_neighborhood_id,
        complement: address.complement,
        reference: address.reference,
        # Sem login: o ponto no mapa só sai quando o checkout precisa dele (taxa por km)
        latitude: (address.latitude if per_km_shop?),
        longitude: (address.longitude if per_km_shop?)
      } : nil
    }
  end

  def by_phone
    phone = params[:phone]
    normalized_phone = phone.to_s.gsub(/\D/, "")
    return render json: { error: "Telefone obrigatório" }, status: :bad_request if normalized_phone.length < 8

    # Busca clientes com este telefone
    customer_ids = Customer.where("REPLACE(REPLACE(REPLACE(REPLACE(cellphone, ' ', ''), '-', ''), '(', ''), ')', '') = ?", normalized_phone).pluck(:id)

    # Busca todos os pedidos que tenham o telefone normalized_phone ou que pertençam aos clientes encontrados
    orders = Order.where("REPLACE(REPLACE(REPLACE(REPLACE(customer_phone, ' ', ''), '-', ''), '(', ''), ')', '') = ?", normalized_phone)
    orders = orders.or(Order.where(customer_id: customer_ids)) if customer_ids.any?

    orders = orders.order(created_at: :desc)

    render json: OrderSerializer.anonymous(orders)
  end

  private

  def per_km_shop?
    ShopDeliveryConfig.find_by(shop_id: params[:shop_id])&.per_km?
  end

  def saved_address_for(normalized_phone)
    customer = Customer.find_by(cellphone: normalized_phone)
    return nil unless customer

    CustomerAddress.where(customer_id: customer.id, shop_id: params[:shop_id]).ordered.first
  end

  def order_created_response(order)
    response = { message: "Pedido criado com sucesso", order_id: order.id, order_token: order.public_token }
    if order.asaas_pix?
      response[:pix_code] = order.asaas_pix_code
      response[:pix_expires_at] = order.asaas_pix_expires_at
    end
    response
  end

  def order_params
    params.require(:order).permit(
      :shop_id,
      :withdrawal,
      :payment_method,
      :coupon_code,
      :observation,
      :delivery_observation,
      :expected_delivery_fee,
      :scheduled_for,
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
        extras_ids: [],
        prepare_methods_ids: [],
        selected_shared_complements_ids: [],
        steps: [
          :catalog_item_step_id,
          :catalog_item_step_option_id
        ]
      ]
    )
  end
end
