module Orders
  module Interactors
    class Find
      include Interactor
      include SentryCapturable

      delegate :order_id, :shop_id, to: :context

      def call
        context.fail!(message: "Order not found") if order.nil?
        context.order = order
      end

      private

      def order
        @order ||= scope.find_by(id: order_id)
      end

      def scope
        shop_id.present? ? Order.where(shop_id: shop_id) : Order
      end
    end
  end
end
