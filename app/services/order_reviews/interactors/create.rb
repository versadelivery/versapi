module OrderReviews
  module Interactors
    class Create
      include Interactor

      delegate :review_token, :rating, :comment, to: :context

      def call
        order = Order.find_by(review_token: review_token)
        context.fail!(error: "Link de avaliação inválido") unless order
        context.fail!(error: "Pedido ainda não foi entregue") unless order.delivered?
        context.fail!(error: "Pedido já foi avaliado") if order.order_review.present?

        context.order_review = OrderReview.create!(
          order: order,
          shop: order.shop,
          customer: order.customer,
          rating: rating,
          comment: comment
        )
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end
    end
  end
end
