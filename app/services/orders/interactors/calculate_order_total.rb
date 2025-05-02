module Orders
  module Interactors
    class CalculateOrderTotal
      include Interactor

      delegate :order, to: :context

      def call
        update_order_total
      end

      private

      def update_order_total
        order.update(total_price: calculate_order_total)
      end

      def calculate_order_total
        return order.total_items_price + order.delivery_fee if order.delivery_fee.present? && order.delivery_fee > 0
        order.total_items_price
      end
    end
  end
end
