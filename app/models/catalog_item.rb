class CatalogItem < ApplicationRecord
  belongs_to :catalog_group

  has_many :catalog_item_extras, dependent: :destroy
  has_many :catalog_item_prepare_methods, dependent: :destroy
  has_many :catalog_item_steps, dependent: :destroy
  has_many :catalog_items_complement_groups, dependent: :destroy
  has_many :catalog_complement_groups, through: :catalog_items_complement_groups
  has_many :catalog_items_ingredients, dependent: :destroy
  has_many :ingredients, through: :catalog_items_ingredients


  scope :active_only, -> { where(active: true) }

  accepts_nested_attributes_for :catalog_item_extras, allow_destroy: true
  accepts_nested_attributes_for :catalog_item_prepare_methods, allow_destroy: true
  accepts_nested_attributes_for :catalog_item_steps, allow_destroy: true

  has_one_attached :image

  validates :name, presence: true, uniqueness: { scope: :catalog_group_id }
  validates :item_type, presence: true

  enum :item_type, {
    unit: 0,
    weight_per_kg: 1,
    weight_per_g: 2
  }

  ASSEMBLY_PRICING_MODES = %w[sum highest].freeze

  validates :assembly_pricing_mode, inclusion: { in: ASSEMBLY_PRICING_MODES }

  validates :measure_interval, presence: true, if: -> { weight_per_kg? || weight_per_g? }
  validates :min_weight, presence: true, if: -> { weight_per_kg? || weight_per_g? }
  validates :max_weight, presence: true, if: -> { weight_per_kg? || weight_per_g? }

  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :price_with_discount, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :measure_interval, numericality: { greater_than: 0 }, allow_nil: true
  validates :min_weight, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :max_weight, numericality: { greater_than: 0 }, allow_nil: true
  validates :priority, numericality: { only_integer: true }
  validates :cost, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :ncm_code, length: { maximum: 20 }, allow_nil: true
  validates :prepare_methods_limit, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

  validate :max_weight_greater_than_min_weight
  validate :promotion_tag_requires_discount

  private

  def max_weight_greater_than_min_weight
    return if min_weight.blank? || max_weight.blank?

    if max_weight <= min_weight
      errors.add(:max_weight, "deve ser maior que o peso mínimo")
    end
  end

  def promotion_tag_requires_discount
    return unless promotion_tag

    if price_with_discount.blank?
      errors.add(:promotion_tag, "requer que o preço com desconto seja preenchido")
    elsif price_with_discount >= price
      errors.add(:promotion_tag, "requer que o preço com desconto seja menor que o preço normal")
    end
  end
end
