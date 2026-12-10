class PrintJob < ApplicationRecord
  MODES = %w[summary complete].freeze
  FONT_SIZES = %w[small medium large].freeze
  SOURCES = %w[manual automatic].freeze
  STATUSES = %w[pending processing printed failed].freeze

  belongs_to :shop
  belongs_to :order

  validates :receipt_mode, inclusion: { in: MODES }
  validates :font_size, inclusion: { in: FONT_SIZES }
  validates :source, inclusion: { in: SOURCES }
  validates :status, inclusion: { in: STATUSES }

  scope :available, lambda {
    where("status IN (?) OR (status = ? AND claimed_at < ?)", [ "pending", "failed" ], "processing", 2.minutes.ago)
      .where("attempts < 5")
  }
end
