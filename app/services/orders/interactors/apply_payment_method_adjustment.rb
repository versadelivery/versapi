module Orders
  module Interactors
    class ApplyPaymentMethodAdjustment
      include Interactor
      include SentryCapturable

      delegate :order, :params, to: :context

      def call
        # Pagamento dividido: o preço não muda conforme a forma, então não há acréscimo/desconto por forma
        return if context.payments.present?
        payment_method = params[:payment_method]
        return if payment_method.blank?

        config = order.shop.shop_payment_config
        return if config.blank?

        adjustment = config.adjustment_for(payment_method)
        return if adjustment[:adjustment_type] == "none"

        amount = calculate_amount(adjustment)
        amount = -amount if adjustment[:adjustment_type] == "discount"

        order.update!(payment_adjustment_amount: amount)
      end

      private

      def calculate_amount(adjustment)
        if adjustment[:value_type] == "fixed"
          adjustment[:adjustment_value]
        else
          order.total_items_price * (adjustment[:adjustment_value] / 100.0)
        end
      end
    end
  end
end
