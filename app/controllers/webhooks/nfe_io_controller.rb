module Webhooks
  class NfeIoController < ActionController::API
    before_action :verify_hmac_signature

    def receive
      note = FiscalNote.find_by(provider_id: params[:id])
      Fiscal::SyncFiscalNoteJob.perform_later(note.id) if note
      head :ok
    rescue StandardError => e
      Rails.logger.error("[NfeIo Webhook] #{e.message}")
      head :unprocessable_entity
    end

    private

    def verify_hmac_signature
      secret = ENV.fetch("NFEIO_WEBHOOK_SECRET", nil)
      return if secret.blank?

      received = request.headers["X-Hub-Signature"].to_s
      expected = "sha256=#{OpenSSL::HMAC.hexdigest('sha256', secret, request.raw_post)}"
      head :unauthorized unless ActiveSupport::SecurityUtils.secure_compare(expected, received)
    end
  end
end
