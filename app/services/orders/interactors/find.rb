module Orders
  module Interactors
    class Find
      include Interactor

      delegate :order_id, to: :context

      def call
        raise "Order not found" if order.nil?
        context.order = order
      end

      private

      def order
        @order ||= Order.find(order_id)
      end
    end
  end
end
