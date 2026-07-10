class MonthlyCharge < ApplicationRecord
  belongs_to :shop
  has_one :commission, dependent: :destroy

  enum :status, {
    pending: 0,
    paid: 1,
    cancelled: 2,
    overdue: 3
  }

  enum :billing_tier, {
    free: 0,
    tier_39: 1,
    tier_79: 2,
    tier_129: 3,
    tier_199: 4,
    tier_279: 5,
    tier_349: 6
  }, prefix: :tier

  validates :reference_month, presence: true, inclusion: { in: 1..12 }
  validates :reference_year, presence: true
  validates :monthly_revenue, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :charge_amount, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :due_date, presence: true
  validates :shop_id, uniqueness: {
    scope: [ :reference_year, :reference_month ],
    message: "já possui cobrança para este período"
  }

  scope :for_period, ->(year, month) { where(reference_year: year, reference_month: month) }
  scope :unpaid, -> { where(status: [ :pending, :overdue ]) }
  scope :overdue_for_blocking, -> { where(status: :overdue).where("due_date <= ?", 3.days.ago) }

  BILLING_TIERS = {
    free:     { min: 0,       max: 799.99,    amount: 0 },
    tier_39:  { min: 800,     max: 2999.99,   amount: 39 },
    tier_79:  { min: 3000,    max: 7999.99,   amount: 79 },
    tier_129: { min: 8000,    max: 19999.99,  amount: 129 },
    tier_199: { min: 20000,   max: 49999.99,  amount: 199 },
    tier_279: { min: 50000,   max: 119999.99, amount: 279 },
    tier_349: { min: 120000,  max: Float::INFINITY, amount: 349 }
  }.freeze

  class << self
    def calculate_tier_and_amount(revenue)
      BILLING_TIERS.each do |tier, config|
        if revenue >= config[:min] && revenue <= config[:max]
          return { tier: tier, amount: config[:amount] }
        end
      end
      { tier: :tier_349, amount: 349 }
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
