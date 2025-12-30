module Billing
  class ProcessWebhookJob < ApplicationJob
    queue_as :webhooks
    retry_on StandardError, wait: 30.seconds, attempts: 3

    def perform(webhook_log_id)
      webhook_log = AsaasWebhookLog.find(webhook_log_id)

      result = Billing::Interactors::ProcessAsaasWebhook.call(
        webhook_log: webhook_log
      )

      if result.success?
        webhook_log.mark_processed!
        Rails.logger.info("[Billing] Webhook #{webhook_log_id} processado com sucesso")
      else
        webhook_log.mark_failed!(result.error)
        Rails.logger.error("[Billing] Erro ao processar webhook #{webhook_log_id}: #{result.error}")
      end
    end
  end
end
