module OrderReviews
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :order_id, :rating, :comment, to: :context

      def call
        order = Order.find_by(id: order_id)
        context.fail!(error: "Pedido não encontrado") unless order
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
        capture_and_fail!(e)
      end
    end
  end
end
