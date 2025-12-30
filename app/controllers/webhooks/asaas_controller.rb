module Webhooks
  class AsaasController < ActionController::API
    before_action :verify_webhook_token

    def receive
      webhook_log = AsaasWebhookLog.create!(
        event_type: params[:event],
        asaas_payment_id: params.dig(:payment, :id),
        payload: params.to_unsafe_h,
        status: :received
      )

      Billing::ProcessWebhookJob.perform_later(webhook_log.id)

      head :ok
    rescue StandardError => e
      Rails.logger.error("[Asaas Webhook] Erro ao receber webhook: #{e.message}")
      head :unprocessable_entity
    end

    private

    def verify_webhook_token
      webhook_token = request.headers["asaas-access-token"]
      expected_token = ENV.fetch("ASAAS_WEBHOOK_TOKEN", nil)

      if expected_token.present? && webhook_token != expected_token
        head :unauthorized
      end
    end
  end
end
