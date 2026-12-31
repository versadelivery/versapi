class CatalogItem < ApplicationRecord
  belongs_to :shop
  belongs_to :catalog_group

  before_validation :sync_shop_from_catalog_group
  validate :catalog_group_belongs_to_same_shop

  # Sempre por id: sem ORDER BY o Postgres devolve linhas reeditadas em outra posição (lista "embaralha" ao salvar)
  has_many :catalog_item_extras, -> { order(:id) }, dependent: :destroy
  has_many :catalog_item_prepare_methods, -> { order(:id) }, dependent: :destroy
  has_many :catalog_item_steps, -> { order(:position, :id) }, dependent: :destroy
  has_many :catalog_items_complement_groups, dependent: :destroy
  has_many :catalog_complement_groups, -> { order(:id) }, through: :catalog_items_complement_groups
  has_many :catalog_items_ingredients, dependent: :destroy
  has_many :ingredients, through: :catalog_items_ingredients
  has_many :catalog_items_free_delivery_neighborhoods, dependent: :destroy
  has_many :free_delivery_neighborhoods, -> { order(:id) },
           through: :catalog_items_free_delivery_neighborhoods,
           source: :shop_delivery_neighborhood
  has_many :order_items, dependent: :nullify

  # Auditoria de preço no catálogo (Relatórios > Auditoria). O nome vai no comentário do registro: o item pode ser apagado depois.
  audited only: [ :price, :price_with_discount ], on: [ :update ]
  before_validation { self.audit_comment = name }


  scope :active_only, -> { where(active: true) }
  scope :in_catalog, -> { active_only.where(available_catalog: true) }

  accepts_nested_attributes_for :catalog_item_extras, allow_destroy: true
  accepts_nested_attributes_for :catalog_item_prepare_methods, allow_destroy: true
  accepts_nested_attributes_for :catalog_item_steps, allow_destroy: true

  has_one_attached :image
  include ValidatesImage

  validates :name, presence: true, uniqueness: { scope: :catalog_group_id }
  validates :item_type, presence: true

  enum :item_type, {
    unit: 0,
    weight_per_kg: 1,
    weight_per_g: 2
  }

  enum :free_delivery_scope, {
    all_areas: 0,
    selected_neighborhoods: 1,
    max_distance: 2
  }, prefix: :free_delivery

  before_validation :normalize_free_delivery_settings
  before_validation { %i[print_name assembly_print_label prepare_print_label extras_print_label].each { |attr| self[attr] = self[attr].to_s.strip.presence } }
  validates :print_name, length: { maximum: 120 }, allow_nil: true
  validates :assembly_print_label, :prepare_print_label, :extras_print_label, length: { maximum: 60 }, allow_nil: true
  after_save :cleanup_free_delivery_neighborhoods

  WEEKDAY_COLUMNS = %w[sunday_active monday_active tuesday_active wednesday_active thursday_active friday_active saturday_active].freeze
  WEEKDAY_LABELS = %w[domingo segunda terça quarta quinta sexta sábado].freeze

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

  normalizes :barcode, with: ->(value) { value.strip.presence }
  validates :barcode, format: { with: /\A\d{8,14}\z/ }, allow_nil: true
  validates :scale_code, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 999_999 }, allow_nil: true
  validate :shared_calendar_free, if: :shared_calendar_changed?
  validate :barcode_unique_in_shop, if: -> { barcode.present? }
  validate :scale_code_unique_in_shop, if: -> { scale_code.present? }

  # Itens da loja que marcaram "código compartilhado" e usam o mesmo código de barras ou da balança
  def self.sharing_code(shop_id:, barcode:, scale_code:, except_id: nil)
    columns = { barcode: barcode.presence, scale_code: scale_code.presence }.compact
    return none if columns.empty?

    condition = columns.keys.map { |c| "catalog_items.#{c} = :#{c}" }.join(" OR ")
    scope = joins(:catalog_group).where(catalog_groups: { shop_id: shop_id }, shared_code: true).where(condition, columns)
    except_id ? scope.where.not(id: except_id) : scope
  end

  # Dias já ocupados por outros itens que compartilham o código: { "monday_active" => "Nome do item" }
  def shared_code_taken_days
    return {} unless shared_code?

    shared_siblings.each_with_object({}) do |sibling, taken|
      WEEKDAY_COLUMNS.each { |col| taken[col] ||= sibling.name if sibling[col] }
    end
  end

  def starting_price
    base_price = price_with_discount.presence || price || 0
    required_steps = catalog_item_steps.to_a.select(&:required?)
    minimum_prices = required_steps.filter_map do |step|
      option_prices = step.catalog_item_step_options.to_a.select(&:active).filter_map { |option| option.price&.to_d }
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
  validates :free_delivery_max_distance_km,
            presence: true,
            numericality: { greater_than: 0 },
            if: -> { free_delivery_enabled? && free_delivery_max_distance? }
  validates :free_delivery_max_distance_km,
            numericality: { greater_than: 0 },
            allow_nil: true
  validate :free_delivery_requires_neighborhoods,
           if: -> { free_delivery_enabled? && free_delivery_selected_neighborhoods? && free_delivery_config_changed? }

  def free_delivery_neighborhood_ids=(ids)
    @free_delivery_neighborhoods_assigned = true
    super
  end

  private

  def sync_shop_from_catalog_group
    self.shop_id ||= catalog_group&.shop_id
  end

  def catalog_group_belongs_to_same_shop
    return if catalog_group.blank? || shop_id.blank?
    return if catalog_group.shop_id == shop_id

    errors.add(:catalog_group_id, "não pertence a esta loja")
  end

  ALREADY_IN_USE = "já está em uso por outro item".freeze

  def shop_items
    CatalogItem.joins(:catalog_group)
               .where(catalog_groups: { shop_id: catalog_group&.shop_id })
               .where.not(id: id)
  end

  # Código compartilhado: só convive com outros itens que também marcaram a caixinha
  def code_taken?(column)
    others = shop_items.where(column => self[column])
    others = others.where(shared_code: false) if shared_code?
    others.exists?
  end

  def shared_siblings
    CatalogItem.sharing_code(shop_id: catalog_group&.shop_id, barcode: barcode, scale_code: scale_code, except_id: id)
  end

  def shared_calendar_changed?
    shared_code? && (new_record? || (WEEKDAY_COLUMNS + %w[shared_code barcode scale_code]).any? { |c| will_save_change_to_attribute?(c) })
  end

  # Calendário compartilhado: itens com o mesmo código não podem vender no mesmo dia
  def shared_calendar_free
    taken = shared_code_taken_days
    WEEKDAY_COLUMNS.each_with_index do |col, index|
      next unless self[col] && taken[col]

      errors.add(:base, "O dia #{WEEKDAY_LABELS[index]} já está em uso pelo item \"#{taken[col]}\" (mesmo código). Desmarque o dia em um dos itens.")
    end
  end

  def barcode_unique_in_shop
    errors.add(:barcode, ALREADY_IN_USE) if code_taken?(:barcode)
  end

  def scale_code_unique_in_shop
    errors.add(:scale_code, ALREADY_IN_USE) if code_taken?(:scale_code)
  end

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

  def normalize_free_delivery_settings
    self.free_delivery_scope = "all_areas" if free_delivery_scope.blank?
    self.free_delivery_max_distance_km = nil unless free_delivery_enabled? && free_delivery_max_distance?
  end

  def cleanup_free_delivery_neighborhoods
    @free_delivery_neighborhoods_assigned = false
    return if free_delivery_enabled? && free_delivery_selected_neighborhoods?

    catalog_items_free_delivery_neighborhoods.delete_all
    free_delivery_neighborhoods.reset
  end

  def free_delivery_config_changed?
    new_record? ||
      will_save_change_to_free_delivery_enabled? ||
      will_save_change_to_free_delivery_scope? ||
      @free_delivery_neighborhoods_assigned
  end

  def free_delivery_requires_neighborhoods
    return if free_delivery_neighborhoods.reject(&:marked_for_destruction?).any?

    errors.add(:free_delivery_neighborhood_ids, "selecione pelo menos um bairro")
  end
end
