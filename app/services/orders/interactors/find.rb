module Orders
  module Interactors
    class Find
      include Interactor
      include SentryCapturable

      delegate :order_id, to: :context

      def call
        context.fail!(message: "Order not found") if order.nil?
        context.order = order
      end

      private

      def order
        @order ||= Order.find_by(id: order_id)
      end
    end
  end
end
