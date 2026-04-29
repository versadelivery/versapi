module Orders
  class ProcessAsaasWebhookJob < ApplicationJob
    queue_as :webhooks
    retry_on StandardError, wait: 30.seconds, attempts: 3

    PAID_EVENTS = %w[PAYMENT_CONFIRMED PAYMENT_RECEIVED].freeze
    CANCELLED_EVENTS = %w[PAYMENT_OVERDUE PAYMENT_DELETED PAYMENT_REFUNDED].freeze

    def perform(shop_id, event_type, asaas_payment_id, payload)
      return unless asaas_payment_id.present?
      return unless (PAID_EVENTS + CANCELLED_EVENTS).include?(event_type)

      order = Order.find_by(asaas_payment_id: asaas_payment_id)

      unless order
        Rails.logger.warn("[Orders Webhook] Pedido não encontrado para payment_id: #{asaas_payment_id}")
        return
      end

      if PAID_EVENTS.include?(event_type)
        handle_payment_confirmed(order, payload)
      elsif CANCELLED_EVENTS.include?(event_type)
        handle_payment_cancelled(order, event_type)
      end
    end

    private

    def handle_payment_confirmed(order, payload)
      return if order.paid_at.present?

      payment_date = payload.dig("payment", "paymentDate")
      paid_at = payment_date ? Time.zone.parse(payment_date) : Time.current
      order.update!(paid_at: paid_at)

      Rails.logger.info("[Orders Webhook] Pedido ##{order.id} marcado como pago via PIX ASAAS")
    end

    def handle_payment_cancelled(order, event_type)
      return if order.cancelled?

      order.update!(
        status: :cancelled,
        cancellation_reason_type: :payment_rejected,
        cancellation_reason: "Pagamento PIX não confirmado: #{event_type}"
      )

      Rails.logger.info("[Orders Webhook] Pedido ##{order.id} cancelado via ASAAS: #{event_type}")
    end
  end
end
