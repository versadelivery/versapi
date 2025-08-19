module Orders
  module Interactors
    class Update
      include Interactor

      delegate :order, :params, to: :context

      def call
        context.order = update_order
      end

      private

      def update_order
        if order.update(order_params)
          order.reload
        else
          context.fail!(message: order.errors.full_messages.join(', '))
        end
      end

      def order_params
        temp_params = {}
        temp_params[:status] = params[:status]
        temp_params[:paid_at] = params[:paid_at] if params[:paid_at].present?
        temp_params
      end
    end
  end
end