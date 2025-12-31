module Billing
  module Interactors
    class CreateAsaasPayment
      include Interactor

      delegate :shop, :monthly_charge, :asaas_customer_id, to: :context

      def call
        return if monthly_charge.charge_amount.zero?
        return if monthly_charge.asaas_payment_id.present?

        result = client.create_payment(payment_params)

        if result[:success]
          update_charge_with_payment(result[:data])
          fetch_pix_data(result[:data][:id])
        else
          context.fail!(error: "Erro ao criar cobrança Asaas: #{result[:error]}")
        end
      end

      private

      def client
        @client ||= AsaasClient.new
      end

      def payment_params
        {
          customer: asaas_customer_id,
          billingType: "UNDEFINED",
          value: monthly_charge.charge_amount.to_f,
          dueDate: monthly_charge.due_date.strftime("%Y-%m-%d"),
          description: "VersAPI - Mensalidade #{monthly_charge.reference_period}",
          externalReference: monthly_charge.id.to_s
        }
      end

      def update_charge_with_payment(payment_data)
        monthly_charge.update!(
          asaas_payment_id: payment_data[:id],
          asaas_invoice_url: payment_data[:invoiceUrl],
          asaas_boleto_url: payment_data[:bankSlipUrl]
        )
      end

      def fetch_pix_data(payment_id)
        pix_result = client.get_pix_qr_code(payment_id)
        if pix_result[:success]
          monthly_charge.update!(asaas_pix_code: pix_result[:data][:payload])
        end
      rescue StandardError => e
        Rails.logger.warn("[Billing] Erro ao buscar QR Code PIX: #{e.message}")
      end
    end
  end
end
