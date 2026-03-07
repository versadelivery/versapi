class OrderReviewsController < ApplicationController
  skip_before_action :authenticate_request!, only: [ :create, :show_by_token ]

  def index
    result = OrderReviews::Interactors::List.call(shop: current_shop)

    if result.success?
      render json: OrderReviewSerializer.new(result.order_reviews)
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def create
    result = OrderReviews::Interactors::Create.call(
      review_token: params[:review_token],
      rating: params[:rating],
      comment: params[:comment]
    )

    if result.success?
      render json: OrderReviewSerializer.new(result.order_review), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def show_by_token
    order = Order.find_by(review_token: params[:token])

    if order.nil?
      render json: { error: "Link de avaliação inválido" }, status: :not_found
      return
    end

    if order.order_review.present?
      render json: {
        already_reviewed: true,
        review: OrderReviewSerializer.new(order.order_review).serializable_hash
      }
      return
    end

    render json: {
      order_id: order.id,
      shop_name: order.shop.name,
      shop_image: order.shop.image.attached? ? Rails.application.routes.url_helpers.rails_blob_url(order.shop.image) : nil
    }
  end
end
