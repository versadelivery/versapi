module Coupons
  module Interactors
    class Create
      include Interactor

      delegate :shop, :params, to: :context

      def call
        context.coupon = shop.coupons.create!(params)
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
