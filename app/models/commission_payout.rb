class CommissionPayout < ApplicationRecord
  belongs_to :group, class_name: "ShopGroup", inverse_of: :commission_payouts
  belongs_to :shop, optional: true
  has_many :commissions, dependent: :nullify

  before_validation :sync_group_and_shop

  enum :status, {
    pending: 0,
    paid: 1
  }

  validates :total_amount, presence: true, numericality: { greater_than: 0 }

  scope :for_group, ->(group) { where(group: group) }
  scope :for_shop, ->(shop) { where(group_id: shop.group_id) }

  def mark_paid!(paid_at: Time.current, notes: nil, receipt_url: nil)
    update!(
      status: :paid,
      paid_at: paid_at,
      notes: notes,
      receipt_url: receipt_url
    )
  end

  private

  def sync_group_and_shop
    self.group ||= shop&.group
    self.shop ||= group&.primary_shop
  end
end
