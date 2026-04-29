module OrderReviews
  module Interactors
    class List
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        context.order_reviews = shop.order_reviews.recent.includes(:customer, :order)
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
