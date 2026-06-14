module Orders
  module Interactors
    class CalculateItemsTotal
      include Interactor
      include SentryCapturable

      delegate :order, to: :context

      def call
        update_order_items_total
      end

      private

      def update_order_items_total
        order.update(total_items_price: calculate_items_total)
      end

      def calculate_items_total
        order.order_items.sum(:total_price)
      end
    end
  end
end
