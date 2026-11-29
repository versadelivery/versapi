module Orders
  module Interactors
    class ApplyPaymentMethodAdjustment
      include Interactor
      include SentryCapturable

      delegate :order, :params, to: :context

      # Roda depois da taxa, do cupom e do ajuste de retirada: o valor base do pedido já está fechado.
      def call
        return apply_split if context.payments.present?

        method = params[:payment_method]
        return if method.blank?

        adjustment = Orders::PaymentPlan.adjustment(order, method)
        order.update!(payment_adjustment_amount: adjustment) unless adjustment.zero?
      end

      private

      # Dividido: cada forma leva o acréscimo/desconto dela sobre a sua parte
      def apply_split
        parts = Orders::PaymentPlan.split(order, context.payments)
        unless parts
          order.coupon&.decrement!(:usage_count)
          order.destroy
          context.fail!(error: Orders::PaymentPlan::SPLIT_ERROR)
        end

        context.payments = parts
        order.update!(payment_adjustment_amount: parts.sum { |part| part[:adjustment_amount] })
      end
    end
  end
end
