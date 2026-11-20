class TableSession < ApplicationRecord
  belongs_to :table
  belongs_to :shop
  belongs_to :opened_by, class_name: "User", optional: true
  belongs_to :closed_by, class_name: "User", optional: true
  has_many :orders

  enum :status, { open: 0, closed: 1 }

  validates :opened_at, presence: true
  validates :customer_count, numericality: { only_integer: true, greater_than: 0 }
  validates :total_amount, numericality: { greater_than_or_equal_to: 0 }

  scope :active, -> { where(status: :open) }
  scope :history, -> { where(status: :closed).order(closed_at: :desc) }

  def orders_total
    orders.where.not(status: :cancelled).sum(:total_price)
  end

  def duration_minutes
    end_time = closed_at || Time.current
    ((end_time - opened_at) / 60).round
  end
end
