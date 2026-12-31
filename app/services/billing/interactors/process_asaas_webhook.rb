module Billing
  module Interactors
    class ProcessAsaasWebhook
      include Interactor
      include SentryCapturable

      delegate :webhook_log, to: :context

      PAYMENT_EVENTS = %w[
        PAYMENT_CONFIRMED
        PAYMENT_RECEIVED
        PAYMENT_OVERDUE
        PAYMENT_DELETED
        PAYMENT_REFUNDED
      ].freeze

      def call
        return unless PAYMENT_EVENTS.include?(webhook_log.event_type)

        payment_id = webhook_log.payload.dig("payment", "id")
        charge = MonthlyCharge.find_by(asaas_payment_id: payment_id)

        unless charge
          context.fail!(error: "Cobrança não encontrada para payment_id: #{payment_id}")
          return
        end

        process_event(charge)
      end

      private

      def process_event(charge)
        case webhook_log.event_type
        when "PAYMENT_CONFIRMED", "PAYMENT_RECEIVED"
          handle_payment_confirmed(charge)
        when "PAYMENT_OVERDUE"
          charge.mark_as_overdue!
        when "PAYMENT_DELETED", "PAYMENT_REFUNDED"
          handle_payment_cancelled(charge)
        end
      end

      def handle_payment_confirmed(charge)
        payment_date = webhook_log.payload.dig("payment", "paymentDate")
        charge.mark_as_paid!(payment_date ? Date.parse(payment_date) : Time.current)

        UnblockShop.call(group: charge.group, shop: charge.shop) if charge.group&.billing_delinquent?
        Commissions::Interactors::GenerateForCharge.call(monthly_charge: charge)
      end

      def handle_payment_cancelled(charge)
        charge.cancel!("Cancelado via Asaas: #{webhook_log.event_type}")
        Commissions::Interactors::ReverseForCharge.call(monthly_charge: charge)
      end
    end
  end
end
