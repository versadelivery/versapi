class MonthlyCharge < ApplicationRecord
  belongs_to :shop

  enum :status, {
    pending: 0,
    paid: 1,
    cancelled: 2,
    overdue: 3
  }

  enum :billing_tier, {
    free: 0,
    tier_64: 1,
    tier_128: 2,
    tier_192: 3
  }, prefix: :tier

  validates :reference_month, presence: true, inclusion: { in: 1..12 }
  validates :reference_year, presence: true
  validates :monthly_revenue, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :charge_amount, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :due_date, presence: true
  validates :shop_id, uniqueness: {
    scope: [ :reference_year, :reference_month ],
    message: "ja possui cobranca para este periodo"
  }

  scope :for_period, ->(year, month) { where(reference_year: year, reference_month: month) }
  scope :unpaid, -> { where(status: [ :pending, :overdue ]) }
  scope :overdue_for_blocking, -> { where(status: :overdue).where("due_date <= ?", 7.days.ago) }

  BILLING_TIERS = {
    free: { min: 0, max: 1999.99, amount: 0 },
    tier_64: { min: 2000, max: 6999.99, amount: 64 },
    tier_128: { min: 7000, max: 20999.99, amount: 128 },
    tier_192: { min: 21000, max: Float::INFINITY, amount: 192 }
  }.freeze

  class << self
    def calculate_tier_and_amount(revenue)
      BILLING_TIERS.each do |tier, config|
        if revenue >= config[:min] && revenue <= config[:max]
          return { tier: tier, amount: config[:amount] }
        end
      end
      { tier: :tier_192, amount: 192 }
    end
  end

  def reference_period
    "#{reference_month.to_s.rjust(2, '0')}/#{reference_year}"
  end

  def mark_as_paid!(payment_date = Time.current)
    update!(status: :paid, paid_at: payment_date)
  end

  def mark_as_overdue!
    update!(status: :overdue) if pending?
  end

  def cancel!(reason = nil)
    update!(status: :cancelled, cancelled_at: Time.current, cancellation_reason: reason)
  end
end
