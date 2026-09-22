module Orders
  module Interactors
    class CalculateOrderTotal
      include Interactor
      include SentryCapturable

      delegate :order, to: :context

      def call
        update_order_total
      end

      private

      def update_order_total
        order.update(total_price: calculate_order_total)
      end

      def calculate_order_total
        total = order.total_items_price
        total += order.delivery_fee if order.delivery_fee.present? && order.delivery_fee > 0
        total -= order.discount_amount if order.discount_amount.present? && order.discount_amount > 0
        total += order.payment_adjustment_amount if order.payment_adjustment_amount.present?
        total += order.pickup_adjustment_amount if order.pickup_adjustment_amount.present?
        [ total, 0 ].max
      end
    end
  end
end
