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
        p = params || {}
        status = p[:status].presence || p['status'].presence
        paid_flag = if p.key?(:paid_at) || p.key?('paid_at')
          ActiveModel::Type::Boolean.new.cast(p[:paid_at] || p['paid_at'])
        else
          nil
        end

        temp_params[:status] = status if status.present?
        temp_params[:paid_at] = Time.now if paid_flag == true
        temp_params
      end
    end
  end
end