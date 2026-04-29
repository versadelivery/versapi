module Delivery
  module Interactors
    class UpdateStatus
      include Interactor
      include SentryCapturable

      delegate :delivery_person, :order_id, :status, to: :context

      ALLOWED_TRANSITIONS = {
        "ready" => "left_for_delivery",
        "left_for_delivery" => "delivered"
      }.freeze

      def call
        order = Order.find_by(id: order_id, delivery_person_user_id: delivery_person.id)
        context.fail!(error: "Pedido não encontrado") unless order

        expected = ALLOWED_TRANSITIONS[order.status]
        unless expected == status
          context.fail!(error: "Transição de status não permitida. Status atual: '#{order.status}'")
        end

        if order.update(status: status)
          context.order = order
        else
          context.fail!(error: order.errors.full_messages.join(", "))
        end
      end
    end
  end
end
