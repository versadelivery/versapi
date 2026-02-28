class Table < ApplicationRecord
  belongs_to :shop
  has_many :table_sessions, dependent: :destroy

  enum :shape, { square: 0, round: 1, rectangle: 2 }

  validates :number, presence: true, uniqueness: { scope: :shop_id }
  validates :capacity, numericality: { only_integer: true, greater_than: 0 }

  scope :active_only, -> { where(active: true) }
  scope :ordered, -> { order(:number) }

  def occupied?
    table_sessions.exists?(status: :open)
  end

  def available?
    active? && !occupied?
  end

  def current_session
    table_sessions.find_by(status: :open)
  end
end
