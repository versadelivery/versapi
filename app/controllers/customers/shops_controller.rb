class Customers::ShopsController < CustomersController
  skip_before_action :authenticate_request!, only: [ :show, :index ]

  def index
    @shops = Shop.select(:slug, :name, :updated_at)
    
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

    if @shop.present?
      render json: ShopSerializer.new(@shop)
    else
      render json: { error: "Shop not found" }, status: :not_found
    end
  end
end
