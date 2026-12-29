class ShopDeliveryDistanceTier < ApplicationRecord
  belongs_to :shop_delivery_config

  scope :ordered, -> { order(min_km: :asc) }

  validates :min_km, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :max_km, numericality: { greater_than: 0 }, allow_nil: true
  validates :amount, presence: true, numericality: { greater_than_or_equal_to: 0 }

  validates :min_value_free_delivery, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  validate :max_km_greater_than_min_km
  validate :does_not_overlap_sibling_tiers

  def covers?(distance_km)
    distance_km >= min_km && (max_km.nil? || distance_km < max_km)
  end

  private

  def max_km_greater_than_min_km
    return if max_km.nil? || min_km.nil?

    errors.add(:max_km, "deve ser maior que a distância inicial") if max_km <= min_km
  end

  def does_not_overlap_sibling_tiers
    return if min_km.nil? || shop_delivery_config_id.nil?

    siblings = self.class.where(shop_delivery_config_id: shop_delivery_config_id)
    siblings = siblings.where.not(id: id) if persisted?

    overlapping = siblings.any? do |sibling|
      starts_before_sibling_ends = max_km.nil? || sibling.min_km < max_km
      ends_after_sibling_starts = sibling.max_km.nil? || min_km < sibling.max_km
      starts_before_sibling_ends && ends_after_sibling_starts
    end

    errors.add(:base, "faixas de distância não podem se sobrepor") if overlapping
  end
end
