class MonthlyCharge < ApplicationRecord
  belongs_to :group, class_name: "ShopGroup", inverse_of: :monthly_charges
  belongs_to :shop, optional: true
  has_one :commission, dependent: :destroy

  enum :status, {
    pending: 0,
    paid: 1,
    cancelled: 2,
    overdue: 3
  }

  enum :billing_tier, {
    free: 0,
    tier_29: 1,
    tier_59: 2,
    tier_99: 3,
    tier_149: 4,
    tier_219: 5,
    tier_299: 6
  }, prefix: :tier

  before_validation :sync_group_and_shop

  validates :reference_month, presence: true, inclusion: { in: 1..12 }
  validates :reference_year, presence: true
  validates :monthly_revenue, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :charge_amount, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :due_date, presence: true
  validates :group_id, uniqueness: {
    scope: [ :reference_year, :reference_month ],
    message: "já possui cobrança para este período"
  }

  scope :for_period, ->(year, month) { where(reference_year: year, reference_month: month) }
  scope :unpaid, -> { where(status: [ :pending, :overdue ]) }
  scope :overdue_for_blocking, -> { where(status: :overdue).where("due_date <= ?", 3.days.ago) }

  class << self
    def calculate_tier_and_amount(revenue)
      config = BillingTier.configuration.find do |tier|
        revenue.to_d >= tier[:min_revenue].to_d && (tier[:max_revenue].nil? || revenue.to_d <= tier[:max_revenue].to_d)
      end || BillingTier.configuration.last

      { tier: config[:key].to_sym, amount: config[:amount].to_d }
    end

    def tier_details(tier)
      config = BillingTier.configuration.find { |entry| entry[:key] == tier.to_s } || BillingTier.configuration.first
      { name: config[:name], amount: config[:amount].to_d, color: config[:color] }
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

  private

  def sync_group_and_shop
    self.group ||= shop&.group
    self.shop ||= group&.primary_shop
  end
end
