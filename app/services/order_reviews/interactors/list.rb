module OrderReviews
  module Interactors
    class List
      include Interactor

      delegate :shop, to: :context

      def call
        context.order_reviews = shop.order_reviews.recent.includes(:customer, :order)
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
