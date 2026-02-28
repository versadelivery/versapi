module Coupons
  module Interactors
    class Update
      include Interactor

      delegate :shop, :coupon, :params, to: :context

      def call
        validate_ownership
        coupon.update!(params)
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def validate_ownership
        return if coupon.shop_id == shop.id
        context.fail!(error: "Não autorizado")
      end
    end
  end
end
