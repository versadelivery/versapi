class CommissionPayout < ApplicationRecord
  belongs_to :shop
  has_many :commissions, dependent: :nullify

  enum :status, {
    pending: 0,
    paid: 1
  }

  validates :total_amount, presence: true, numericality: { greater_than: 0 }

  scope :for_shop, ->(shop) { where(shop: shop) }

  def mark_paid!(paid_at: Time.current, notes: nil, receipt_url: nil)
    update!(
      status: :paid,
      paid_at: paid_at,
      notes: notes,
      receipt_url: receipt_url
    )
  end
end
