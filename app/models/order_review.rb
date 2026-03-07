class OrderReview < ApplicationRecord
  belongs_to :order
  belongs_to :shop
  belongs_to :customer, optional: true

  validates :rating, presence: true, inclusion: { in: 1..5 }
  validates :order_id, uniqueness: true

  scope :positive, -> { where("rating >= ?", 4) }
  scope :recent, -> { order(created_at: :desc) }
end
