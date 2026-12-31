class Customers::SessionsController < CustomersController
  skip_before_action :authenticate_request!, only: [ :register, :login ]

  def register
    group = resolve_group
    if group == :not_found
      return render json: { error: "Loja não encontrada" }, status: :not_found
    end

    result = Customers::Organizers::Register.call(params: register_params, group: group)

    if result.success?
      render json: { customer: public_customer(result.customer), token: result.token }, status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def login
    group = resolve_group
    if group == :not_found
      return render json: { error: "Loja não encontrada" }, status: :not_found
    end

    result = Customers::Organizers::Login.call(params: login_params, group: group)

    if result.success?
      render json: { customer: public_customer(result.customer), token: result.token }, status: :ok
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  private

  def resolve_group
    group_slug = params[:group_slug].presence || params.dig(:customer, :group_slug).presence
    group_id = params[:group_id].presence || params.dig(:customer, :group_id).presence
    shop_id = params[:shop_id].presence || params.dig(:customer, :shop_id).presence

    if group_slug.present?
      ShopGroup.friendly.find(group_slug)
    elsif group_id.present?
      ShopGroup.find(group_id)
    elsif shop_id.present?
      shop = Shop.find_by(id: shop_id) || Shop.find_by(slug: shop_id)
      shop ? shop.group : :not_found
    else
      ShopGroup.order(:id).first
    end
  rescue ActiveRecord::RecordNotFound
    :not_found
  end

  # nunca devolve o hash da senha para o navegador
  def public_customer(customer)
    customer.as_json(only: %i[id group_id name email cellphone blocked created_at])
  end

  def register_params
    params.require(:customer).permit(:email, :name, :cellphone, :password)
  end

  def login_params
    params.require(:customer).permit(:email, :password)
  end
end
