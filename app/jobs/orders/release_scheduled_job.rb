module Orders
  # Libera o pedido agendado no horário combinado. Seguro para rodar duas vezes (ver ReleaseScheduled).
  class ReleaseScheduledJob < ApplicationJob
    queue_as :default
    retry_on StandardError, wait: 30.seconds, attempts: 5

    def perform(order_id)
      order = Order.find_by(id: order_id)
      return unless order&.scheduled_pending?
      return if order.scheduled_for > Time.current

      result = Orders::Interactors::ReleaseScheduled.call(order: order)
      raise result.error.to_s if result.failure?
    end
  end
end
