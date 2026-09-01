class Customers::ShopsController < CustomersController
  skip_before_action :authenticate_request!, only: [ :show, :index, :delivery_quote, :address_suggestions ]

  def index
    @shops = Shop.where(approved: true).select(:slug, :name, :updated_at)

    render json: {
      data: @shops.map do |shop|
        {
          id: shop.slug,
          type: "shop",
          attributes: {
            slug: shop.slug,
            name: shop.name,
            updated_at: shop.updated_at
          }
        }
      end
    }
  end

  def show
    @shop = Shop.friendly.find(params[:id])

    if @shop.blank?
      render json: { error: "Loja não encontrada" }, status: :not_found
      return
    end

    unless @shop.approved?
      render json: { error: "Esta loja está temporariamente indisponível", code: "shop_not_approved" }, status: :forbidden
      return
    end

    render json: ShopSerializer.new(@shop)
  end

  def delivery_quote
    @shop = Shop.friendly.find(params[:id])

    result = Shops::Interactors::QuoteDeliveryFee.call(
      shop: @shop,
      address_text: params[:address],
      latitude: params[:latitude],
      longitude: params[:longitude],
      order_total: params[:order_total],
      request_ip: request.remote_ip
    )

    if result.success?
      render json: {
        delivery_fee: result.delivery_fee,
        distance_km: result.distance_km,
        deliverable: result.deliverable,
        latitude: result.latitude,
        longitude: result.longitude,
        resolved_address: result.resolved_address
      }
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Loja não encontrada" }, status: :not_found
  end

  def address_suggestions
    @shop = Shop.friendly.find(params[:id])

    result = Shops::Interactors::SearchAddress.call(shop: @shop, query: params[:query], city: params[:city], state: params[:state])

    if result.success?
      render json: { suggestions: result.suggestions }
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Loja não encontrada" }, status: :not_found
  end
end
