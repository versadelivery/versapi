class Customers::ShopsController < CustomersController
  skip_before_action :authenticate_request!, only: [ :show, :index ]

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
end
