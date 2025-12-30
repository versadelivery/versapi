class AsaasWebhookLog < ApplicationRecord
  enum :status, {
    received: 0,
    processed: 1,
    failed: 2
  }

  validates :event_type, presence: true
  validates :payload, presence: true

  def mark_processed!
    update!(status: :processed)
  end

  def mark_failed!(error)
    update!(status: :failed, error_message: error)
  end
end
