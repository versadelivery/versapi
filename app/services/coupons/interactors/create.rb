module Coupons
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :shop, :params, to: :context

      def call
        context.coupon = shop.coupons.create!(params)
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
