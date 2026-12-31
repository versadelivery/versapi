module Billing
  module Interactors
    class SyncAsaasPayment
      include Interactor
      include SentryCapturable

      delegate :monthly_charge, to: :context

      PAID_STATUSES = %w[RECEIVED CONFIRMED RECEIVED_IN_CASH].freeze
      OVERDUE_STATUSES = %w[OVERDUE].freeze
      CANCELLED_STATUSES = %w[REFUNDED DELETED].freeze

      def call
        return unless monthly_charge.asaas_payment_id.present?
        return if monthly_charge.paid? || monthly_charge.cancelled?

        result = client.get_payment(monthly_charge.asaas_payment_id)

        if result[:success]
          process_payment_status(result[:data])
        else
          Rails.logger.warn("[Billing] Erro ao sincronizar pagamento #{monthly_charge.id}: #{result[:error]}")
        end
      end

      private

      def client
        @client ||= AsaasClient.new
      end

      def process_payment_status(payment_data)
        status = payment_data[:status]

        if PAID_STATUSES.include?(status)
          handle_payment_confirmed(payment_data)
        elsif OVERDUE_STATUSES.include?(status)
          monthly_charge.mark_as_overdue!
        elsif CANCELLED_STATUSES.include?(status)
          handle_payment_cancelled(status)
        end
      end

      def handle_payment_confirmed(payment_data)
        payment_date = payment_data[:paymentDate] ? Date.parse(payment_data[:paymentDate]) : Time.current
        monthly_charge.mark_as_paid!(payment_date)

        UnblockShop.call(group: monthly_charge.group, shop: monthly_charge.shop) if monthly_charge.group&.billing_delinquent?
        Commissions::Interactors::GenerateForCharge.call(monthly_charge: monthly_charge)
      end

      def handle_payment_cancelled(status)
        monthly_charge.cancel!("Cancelado via Asaas: #{status}")
        Commissions::Interactors::ReverseForCharge.call(monthly_charge: monthly_charge)
      end
    end
  end
end
