class OrderReviewsController < ApplicationController
  skip_before_action :authenticate_request!, only: [ :create, :show ]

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
      order_id: params[:order_id],
      rating: params[:rating],
      comment: params[:comment]
    )

    if result.success?
      render json: without_customer_name(result.order_review), status: :created
    else
      render json: { error: result.error }, status: :unprocessable_entity
    end
  end

  def show
    order = Order.find_by(id: params[:id])

    if order.nil?
      render json: { error: "Pedido não encontrado" }, status: :not_found
      return
    end

    if order.order_review.present?
      render json: {
        already_reviewed: true,
        review: without_customer_name(order.order_review)
      }
      return
    end

    render json: {
      order_id: order.id,
      shop_name: order.shop.name,
      shop_image: order.shop.image.attached? ? Rails.application.routes.url_helpers.rails_blob_url(order.shop.image, only_path: true) : nil
    }
  end

  private

  # Rotas sem login, por id sequencial de pedido: não dizem quem é o cliente
  def without_customer_name(review)
    hash = OrderReviewSerializer.new(review).serializable_hash
    hash[:data][:attributes].delete(:customer_name)
    hash
  end
end
