class Commission < ApplicationRecord
  belongs_to :referrer_group, class_name: "ShopGroup"
  belongs_to :referred_group, class_name: "ShopGroup"
  belongs_to :referrer_shop, class_name: "Shop", optional: true
  belongs_to :referred_shop, class_name: "Shop", optional: true
  belongs_to :monthly_charge
  belongs_to :commission_payout, optional: true

  before_validation :sync_groups_and_shops

  enum :status, {
    pending: 0,
    available: 1,
    paid: 2,
    reversed: 3,
    suspended: 4
  }

  validates :reference_month, presence: true, inclusion: { in: 1..12 }
  validates :reference_year, presence: true
  validates :base_amount, presence: true, numericality: { greater_than: 0 }
  validates :rate, presence: true, numericality: { greater_than: 0 }
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :available_at, presence: true
  validates :monthly_charge_id, uniqueness: true

  scope :for_period, ->(year, month) { where(reference_year: year, reference_month: month) }
  scope :releasable, -> { pending.where("available_at <= ?", Date.current) }
  scope :reversible, -> { where(status: [ :pending, :available ]) }
  scope :blockable, -> { where(status: [ :pending, :available ]) }

  def reference_period
    "#{reference_month.to_s.rjust(2, "0")}/#{reference_year}"
  end

  def release!
    update!(status: :available)
  end

  def reverse!
    update!(status: :reversed)
  end

  def suspend!(reason = nil)
    update!(status: :suspended)
  end

  private

  def sync_groups_and_shops
    self.referrer_group ||= referrer_shop&.group
    self.referred_group ||= referred_shop&.group
    self.referrer_shop ||= referrer_group&.primary_shop
    self.referred_shop ||= referred_group&.primary_shop
  end
end
