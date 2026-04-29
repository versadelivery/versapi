module Coupons
  module Interactors
    class List
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        context.coupons = shop.coupons.order(created_at: :desc)
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
