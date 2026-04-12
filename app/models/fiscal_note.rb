class FiscalNote < ApplicationRecord
  belongs_to :shop
  belongs_to :order

  enum :status, { pending: 0, processing: 1, issued: 2, error: 3, cancelled: 4 }

  validates :order_id, uniqueness: { scope: :shop_id }

  scope :recent, -> { order(created_at: :desc) }
end
