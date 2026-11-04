class Coupon < ApplicationRecord
  belongs_to :shop
  has_many :orders

  enum :discount_type, { fixed_value: 0, percentage: 1 }

  scope :active_only, -> { where(active: true) }
  scope :valid_now, -> { where("starts_at IS NULL OR starts_at <= ?", Time.current).where("expires_at IS NULL OR expires_at > ?", Time.current) }
  scope :not_exhausted, -> { where("usage_limit IS NULL OR usage_count < usage_limit") }

  before_validation :upcase_code

  validates :code, presence: true, uniqueness: { scope: :shop_id }
  validates :value, presence: true, numericality: { greater_than: 0 }
  validates :minimum_order_value, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :usage_limit, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

  validate :percentage_value_limit
  validate :expires_at_after_starts_at

  def expired?
    expires_at.present? && expires_at <= Time.current
  end

  def not_started?
    starts_at.present? && starts_at > Time.current
  end

  def exhausted?
    usage_limit.present? && usage_count >= usage_limit
  end

  def usable?
    active? && !not_started? && !expired? && !exhausted?
  end

  private

  def upcase_code
    self.code = code&.upcase&.strip
  end

  def percentage_value_limit
    return unless percentage? && value.present?

    if value > 100
      errors.add(:value, "deve ser no máximo 100 para desconto percentual")
    end
  end

  def expires_at_after_starts_at
    return if starts_at.blank? || expires_at.blank?

    if expires_at <= starts_at
      errors.add(:expires_at, "deve ser posterior ao início da validade")
    end
  end
end
