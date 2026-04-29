module Webhooks
  class AsaasController < ActionController::API
    before_action :verify_webhook_token, only: [ :receive ]
    before_action :verify_shop_webhook_token, only: [ :receive_order ]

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

    def receive_order
      Orders::ProcessAsaasWebhookJob.perform_later(
        params[:shop_id],
        params[:event],
        params.dig(:payment, :id),
        params.to_unsafe_h
      )

      head :ok
    rescue StandardError => e
      Rails.logger.error("[Asaas Order Webhook] Erro ao receber webhook: #{e.message}")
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

    def verify_shop_webhook_token
      shop = Shop.find_by(id: params[:shop_id])
      return head :not_found unless shop

      expected_token = shop.shop_payment_config&.asaas_webhook_token
      return head :unauthorized if expected_token.blank?

      provided_token = request.headers["asaas-access-token"]
      head :unauthorized unless provided_token == expected_token
    end
  end
end
