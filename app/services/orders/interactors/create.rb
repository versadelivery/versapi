module Orders
  module Interactors
    class Create
      include Interactor

      delegate :customer, :shop, :params, to: :context

      def call
        context.fail!(error: "Cliente bloqueado") if customer&.blocked?

        context.order = create_order
      end

      private

      def create_order
        Order.create!(
          customer: customer,
          shop: shop,
          status: shop.auto_accept_orders? ? :accepted : :received,
          withdrawal: params[:withdrawal],
          payment_method: params[:payment_method],
          customer_name: params[:customer_name],
          customer_phone: params[:customer_phone]
        )
      end
    end
  end
end
