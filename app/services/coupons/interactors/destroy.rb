module Coupons
  module Interactors
    class Destroy
      include Interactor
      include SentryCapturable

      IN_USE_MESSAGE = "Este cupom já foi usado em pedidos e não pode ser excluído. Desative-o.".freeze

      delegate :shop, :coupon, to: :context

      def call
        validate_ownership
        context.fail!(error: IN_USE_MESSAGE) if coupon.orders.exists?
        coupon.destroy!
      rescue Interactor::Failure
        raise
      rescue ActiveRecord::InvalidForeignKey
        context.fail!(error: IN_USE_MESSAGE)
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
