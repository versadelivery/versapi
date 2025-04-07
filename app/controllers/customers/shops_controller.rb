class Customers::ShopsController < CustomersController
  skip_before_action :authenticate_request!, only: [ :show ]

  def show
    @shop = Shop.friendly.find(params[:id])

    if @shop.present?
      render json: ShopSerializer.new(@shop)
    else
      render json: { error: "Shop not found" }, status: :not_found
    end
  end
end
