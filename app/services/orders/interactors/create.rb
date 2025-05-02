module Orders
  module Interactors
    class Create
      include Interactor

      delegate :customer, :shop, :params, to: :context

      def call
        context.order = create_order
      end

      private

      def create_order
        Order.create!(
          customer: customer,
          shop: shop,
          status: :received,
          withdrawal: params[:withdrawal],
          payment_method: params[:payment_method]
        )
      end
    end
  end
end
