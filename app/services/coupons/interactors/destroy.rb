module Coupons
  module Interactors
    class Destroy
      include Interactor
      include SentryCapturable

      delegate :shop, :coupon, to: :context

      def call
        validate_ownership
        coupon.destroy!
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
