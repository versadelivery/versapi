class CatalogItem < ApplicationRecord
  belongs_to :catalog_group

  has_many :catalog_item_extras, dependent: :destroy
  has_many :catalog_item_prepare_methods, dependent: :destroy
  has_many :catalog_item_steps, dependent: :destroy

  has_one_attached :image

  validates :name, presence: true
  validates :type, presence: true

  enum :type, {
    unit: 0,
    weight: 1
  }

  validates :unit_of_measurement, presence: true

  enum :unit_of_measurement, {
    kg: 0,
    g: 1
  }

  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :price_with_discount, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :measure_interval, numericality: { greater_than: 0 }, allow_nil: true
  validates :min_weight, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :max_weight, numericality: { greater_than: 0 }, allow_nil: true
  validates :priority, numericality: { only_integer: true }

  validate :max_weight_greater_than_min_weight

  private

  def max_weight_greater_than_min_weight
    return if min_weight.blank? || max_weight.blank?

    if max_weight <= min_weight
      errors.add(:max_weight, "deve ser maior que o peso mínimo")
    end
  end
end
