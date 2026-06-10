module Delivery
  module Interactors
    class UpdateStatus
      include Interactor
      include SentryCapturable

      delegate :delivery_person, :order_id, :status, :cancellation_reason, :cancellation_reason_type, to: :context

      ALLOWED_TRANSITIONS = {
        "ready" => [ "left_for_delivery" ],
        "left_for_delivery" => [ "delivered", "cancelled" ]
      }.freeze

      def call
        order = Order.find_by(id: order_id, delivery_person_user_id: delivery_person.id)
        context.fail!(error: "Pedido não encontrado") unless order

        allowed = ALLOWED_TRANSITIONS[order.status]
        unless allowed&.include?(status)
          context.fail!(error: "Transição de status não permitida. Status atual: '#{order.status}'")
        end

        update_params = { status: status }
        if status == "cancelled"
          update_params[:cancellation_reason] = cancellation_reason if cancellation_reason.present?
          update_params[:cancellation_reason_type] = cancellation_reason_type if cancellation_reason_type.present?
        end

        if order.update(update_params)
          context.order = order
        else
          context.fail!(error: order.errors.full_messages.join(", "))
        end
      end
    end
  end
end
