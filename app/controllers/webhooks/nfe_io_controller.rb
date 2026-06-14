module Webhooks
  class NfeIoController < ActionController::API
    def receive
      note = FiscalNote.find_by(provider_id: params[:id])
      return head :ok unless note

      return head :unauthorized unless valid_signature?(note)

      Fiscal::SyncFiscalNoteJob.perform_later(note.id)
      head :ok
    rescue StandardError => e
      Rails.logger.error("[NfeIo Webhook] #{e.message}")
      head :unprocessable_entity
    end

    private

    def valid_signature?(note)
      secret = note.shop.shop_fiscal_config&.webhook_hmac
      return false if secret.blank?

      received = request.headers["X-Hub-Signature"].to_s
      expected = "sha256=#{OpenSSL::HMAC.hexdigest('sha256', secret, request.raw_post)}"
      ActiveSupport::SecurityUtils.secure_compare(expected, received)
    end
  end
end
