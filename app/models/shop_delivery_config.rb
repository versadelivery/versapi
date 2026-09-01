class ShopDeliveryConfig < ApplicationRecord
  belongs_to :shop

  has_many :shop_delivery_neighborhoods, dependent: :destroy

  enum :delivery_fee_kind, {
    to_be_agreed: 0,
    fixed: 1,
    per_neighborhood: 2,
    per_km: 3
  }

  validates :delivery_fee_kind, presence: true
  validates :amount, presence: true, if: -> { fixed? || per_neighborhood? }
  validates :amount, numericality: { greater_than_or_equal_to: 0 }, if: -> { fixed? || per_neighborhood? }
  validates :price_per_km, presence: true, numericality: { greater_than_or_equal_to: 0 }, if: -> { per_km? }
  validates :base_fee, presence: true, numericality: { greater_than_or_equal_to: 0 }, if: -> { per_km? }
  validates :max_delivery_distance_km, numericality: { greater_than: 0 }, allow_nil: true
  validates :min_value_free_delivery, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :minimum_order_value, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  def delivery_fee_by_neighborhood?
    delivery_fee_kind == "per_neighborhood"
  end

  def delivery_fee_by_distance?
    delivery_fee_kind == "per_km"
  end
end
