class CatalogItem < ApplicationRecord
  belongs_to :catalog_group

  has_many :catalog_item_extras, dependent: :destroy
  has_many :catalog_item_prepare_methods, dependent: :destroy
  has_many :catalog_item_steps, dependent: :destroy
  has_many :catalog_items_complement_groups, dependent: :destroy
  has_many :catalog_complement_groups, through: :catalog_items_complement_groups
  has_many :catalog_items_ingredients, dependent: :destroy
  has_many :ingredients, through: :catalog_items_ingredients
  has_many :order_items, dependent: :nullify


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

  # Itens do template nascem inativos e sem preco (nil, nao 0,00); so ativam com preco > 0
  validates :price, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :activation_requires_price, if: -> { active? && (new_record? || will_save_change_to_active? || will_save_change_to_price?) }
  validates :price_with_discount, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :measure_interval, numericality: { greater_than: 0 }, allow_nil: true
  validates :min_weight, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :max_weight, numericality: { greater_than: 0 }, allow_nil: true
  validates :priority, numericality: { only_integer: true }
  validates :cost, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :ncm_code, length: { maximum: 20 }, allow_nil: true
  validates :prepare_methods_limit, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

  def starting_price
    base_price = price_with_discount.presence || price || 0
    required_steps = catalog_item_steps.to_a.select(&:required?)
    minimum_prices = required_steps.filter_map do |step|
      option_prices = step.catalog_item_step_options.to_a.filter_map { |option| option.price&.to_d }
      option_prices.min unless option_prices.empty?
    end

    assembly_price = if assembly_pricing_mode == "highest"
      minimum_prices.empty? ? 0.to_d : minimum_prices.max * minimum_prices.length
    else
      minimum_prices.sum(0.to_d)
    end

    base_price.to_d + assembly_price
  end

  validate :max_weight_greater_than_min_weight
  # Só valida quando a promoção/preços mudam: itens antigos salvos com a tag e sem desconto
  # continuam podendo ser ativados, ter modos de preparo apagados etc.
  validate :promotion_tag_requires_discount, if: -> {
    will_save_change_to_promotion_tag? || will_save_change_to_price? || will_save_change_to_price_with_discount?
  }

  private

  def activation_requires_price
    # preco 0 so vale para item com etapa obrigatoria (o valor vem das opcoes da etapa)
    return if price.present? && (price > 0 || catalog_item_steps.any?(&:required?))

    errors.add(:price, "Defina o preço para ativar")
  end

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
    elsif price.present? && price_with_discount >= price
      errors.add(:promotion_tag, "requer que o preço com desconto seja menor que o preço normal")
    end
  end
end
