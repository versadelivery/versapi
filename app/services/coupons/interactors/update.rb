module Coupons
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :shop, :coupon, :params, to: :context

      def call
        validate_ownership
        coupon.update!(params)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_ownership
        return if coupon.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end
    end
  end
end
