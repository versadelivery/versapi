module Coupons
  module Interactors
    class List
      include Interactor

      delegate :shop, to: :context

      def call
        context.coupons = shop.coupons.order(created_at: :desc)
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
