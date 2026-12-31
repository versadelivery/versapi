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
    target_group = resolve_requested_group || current_customer.group
    orders = Order.where(customer_id: current_customer.id, group_id: target_group.id)
                  .includes(:shop, shop: :group)
                  .order(created_at: :desc)
    render json: OrderSerializer.new(orders)
  end

  # Endereço para pré-preencher o checkout: compartilhado entre todas as filiais do mesmo grupo
  # (padrão primeiro), casando o bairro pelo nome quando o endereço foi salvo em outra filial.
  def last_order_info
    phone = params[:phone]
    normalized_phone = phone.to_s.gsub(/\D/, "")
    return render json: { error: "Telefone obrigatório" }, status: :bad_request if normalized_phone.length < 8
    # Sem a loja, o endereço sairia do histórico de outros comércios
    return render json: {} if params[:shop_id].blank?

    shop = Shop.find_by(id: params[:shop_id]) || Shop.find_by(slug: params[:shop_id])
    return render json: {} unless shop

    order = Order.where("REPLACE(REPLACE(REPLACE(REPLACE(customer_phone, ' ', ''), '-', ''), '(', ''), ')', '') = ?", normalized_phone)
                 .where(group_id: shop.group_id, withdrawal: false)
                 .where.not(status: :cancelled)
                 .order(created_at: :desc)
                 .includes(:order_address)
                 .first

    saved = saved_address_for(normalized_phone, shop)
    return render json: {} unless order || saved

    address = saved || order&.order_address
    customer = Customer.find_by(group_id: shop.group_id, cellphone: normalized_phone)
    matched_neighborhood_id = resolve_neighborhood_id(address, shop)

    render json: {
      customer_name: order&.customer_name || customer&.name,
      customer_phone: order&.customer_phone || normalized_phone,
      address: address ? {
        address: address.address,
        number: address.number,
        neighborhood: address.neighborhood,
        shop_delivery_neighborhood_id: matched_neighborhood_id,
        complement: address.complement,
        reference: address.reference,
        # Sem login: o ponto no mapa só sai quando o checkout precisa dele (taxa por km)
        latitude: (address.latitude if shop.shop_delivery_config&.per_km?),
        longitude: (address.longitude if shop.shop_delivery_config&.per_km?)
      } : nil
    }
  end

  def by_phone
    phone = params[:phone]
    normalized_phone = phone.to_s.gsub(/\D/, "")
    return render json: { error: "Telefone obrigatório" }, status: :bad_request if normalized_phone.length < 8

    target_group = resolve_requested_group

    customer_scope = Customer.where("REPLACE(REPLACE(REPLACE(REPLACE(cellphone, ' ', ''), '-', ''), '(', ''), ')', '') = ?", normalized_phone)
    customer_scope = customer_scope.where(group_id: target_group.id) if target_group.present?
    customer_ids = customer_scope.pluck(:id)

    orders = Order.where("REPLACE(REPLACE(REPLACE(REPLACE(customer_phone, ' ', ''), '-', ''), '(', ''), ')', '') = ?", normalized_phone)
    orders = orders.or(Order.where(customer_id: customer_ids)) if customer_ids.any?
    orders = orders.where(group_id: target_group.id) if target_group.present?
    orders = orders.includes(:shop, shop: :group).order(created_at: :desc)

    render json: OrderSerializer.anonymous(orders)
  end

  private

  def resolve_requested_group
    if params[:group_slug].present?
      ShopGroup.friendly.find(params[:group_slug])
    elsif params[:group_id].present?
      ShopGroup.find_by(id: params[:group_id])
    elsif params[:shop_id].present?
      (Shop.find_by(id: params[:shop_id]) || Shop.find_by(slug: params[:shop_id]))&.group
    end
  rescue ActiveRecord::RecordNotFound
    nil
  end

  def saved_address_for(normalized_phone, shop)
    customer = Customer.find_by(group_id: shop.group_id, cellphone: normalized_phone)
    return nil unless customer

    CustomerAddress.for_group(shop.group_id).where(customer_id: customer.id).ordered.first
  end

  def resolve_neighborhood_id(address, shop)
    return nil unless address

    if address.is_a?(CustomerAddress)
      address.matching_neighborhood_for(shop)&.id
    else
      config = shop.shop_delivery_config
      return address.shop_delivery_neighborhood_id unless config

      if address.shop_delivery_neighborhood_id &&
         config.shop_delivery_neighborhoods.exists?(id: address.shop_delivery_neighborhood_id)
        return address.shop_delivery_neighborhood_id
      end

      return nil if address.neighborhood.blank?

      config.shop_delivery_neighborhoods.find_by("LOWER(name) = ?", address.neighborhood.to_s.strip.downcase)&.id
    end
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
