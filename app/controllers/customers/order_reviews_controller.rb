class Customers::OrderReviewsController < CustomersController
  skip_before_action :authenticate_request!

  def index
    shop = Shop.friendly.find(params[:shop_id])
    reviews = shop.order_reviews.positive.recent.limit(20).includes(:customer, :order)

    render json: OrderReviewSerializer.new(reviews)
  end
end
