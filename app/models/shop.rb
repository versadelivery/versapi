class Shop < ApplicationRecord
  extend FriendlyId
  friendly_id :name, use: [ :slugged, :history ]

  RESERVED_SLUGS = %w[
    admin super-admin login register auth pedidos delivery avaliar
    privacidade termos sitemap api rails assets images
  ].freeze

  validates :name, presence: true, uniqueness: true
  validates :cellphone, presence: true, uniqueness: true, length: { minimum: 10 }
  validates :slug,
            presence: true,
            uniqueness: { case_sensitive: false },
            length: { in: 3..60 },
            format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/, message: "deve conter apenas letras minúsculas, números e hífens" },
            exclusion: { in: RESERVED_SLUGS, message: "não está disponível" }

  ADDRESS_FIELDS = %i[address_street address_number address_complement address_neighborhood address_city address_state].freeze

  # Ligado só no cadastro da loja (Shops::Interactors::Create): lojas antigas não têm o endereço estruturado
  attr_accessor :require_address

  validates :address_street, :address_neighborhood, :address_city, length: { maximum: 120 }
  validates :address_number, length: { maximum: 20 }
  validates :address_state, length: { is: 2 }, allow_blank: true
  validates :address_complement, length: { maximum: 80 }
  validate :address_required_for_registration, if: :require_address
  validate :blocked_shop_stays_closed

  # "Rua A, 10 - Loja 3 - Centro, Itapajé": mesmo texto mostrado em `address` para quem só lê o campo livre
  def self.compose_address(attributes)
    attributes = attributes.to_h.symbolize_keys
    street_and_number = [ attributes[:address_street], attributes[:address_number] ].map { |part| part.to_s.strip }.compact_blank.join(", ")
    area = [ attributes[:address_neighborhood], [ attributes[:address_city], attributes[:address_state] ].map { |part| part.to_s.strip }.compact_blank.join("/") ].map { |part| part.to_s.strip }.compact_blank.join(", ")

    [ street_and_number, attributes[:address_complement].to_s.strip, area ].compact_blank.join(" - ")
  end

  before_validation :normalize_slug_value
  before_validation { self.address_state = address_state.strip.upcase if address_state.present? }
  before_create :generate_referral_code

  # Referral self-association
  belongs_to :referred_by_shop, class_name: "Shop", optional: true
  has_many :referrals, class_name: "Shop", foreign_key: :referred_by_shop_id, dependent: :nullify

  # Commissions (as referrer and as referred)
  has_many :earned_commissions, class_name: "Commission", foreign_key: :referrer_shop_id, dependent: :destroy
  has_many :generated_commissions, class_name: "Commission", foreign_key: :referred_shop_id, dependent: :destroy
  has_many :commission_payouts, dependent: :destroy
  has_one :shop_reseller_config, dependent: :destroy

  has_one :shop_delivery_config, dependent: :destroy
  has_one :shop_payment_config, dependent: :destroy
  has_one :shop_schedule_config, dependent: :destroy
  has_one :shop_billing_config, dependent: :destroy
  has_one :shop_order_flow_config, dependent: :destroy
  has_one :shop_printer_config, dependent: :destroy
  has_many :print_jobs, dependent: :destroy
  has_many :shop_working_schedules, dependent: :destroy
  has_many :users, dependent: :destroy
  has_many :catalog_groups, dependent: :destroy
  has_many :catalog_categories, dependent: :destroy
  has_many :catalog_complement_groups, dependent: :destroy
  has_many :ingredients, dependent: :destroy

  has_many :cash_registers, dependent: :destroy
  has_many :monthly_charges, dependent: :destroy
  has_many :coupons, dependent: :destroy
  has_many :orders, dependent: :destroy
  has_many :order_reviews, dependent: :destroy
  has_many :tables, dependent: :destroy
  has_many :table_sessions, dependent: :destroy

  scope :delinquent, -> { where(billing_delinquent: true) }
  scope :active_billing, -> { joins(:shop_billing_config).where(shop_billing_configs: { billing_active: true }) }

  belongs_to :default_delivery_person, class_name: "User", optional: true

  has_one_attached :image
  # Banner do painel /admin e da home do app; sem ele os clientes usam a imagem padrão embutida
  has_one_attached :admin_banner

  ADMIN_BANNER_TYPES = %w[image/jpeg image/png image/webp].freeze
  ADMIN_BANNER_MAX_SIZE = 8.megabytes

  before_validation { self.status_text_color = nil if status_text_color.blank? }
  validates :status_text_color, format: { with: /\A#\h{6}\z/, message: "deve ser uma cor hexadecimal (#RRGGBB)" }, allow_nil: true
  validate :admin_banner_valid

  enum :catalog_layout, { list: 0, grid: 1 }
  enum :barcode_not_found_action, { notice: 0, quick_create: 1 }, prefix: true, validate: true
  enum :scale_label_mode, { weight: 0, total: 1 }, prefix: true, validate: true
  enum :business_category, {
    other: 0,
    hamburgueria: 1,
    pizzaria: 2,
    acaiteria: 3,
    padaria: 4,
    confeitaria: 5,
    restaurante: 6,
    lanchonete: 7,
    sorveteria: 8,
    cafeteria: 9,
    bar: 10,
    doceria: 11,
    sushi: 12,
    churrascaria: 13,
    pastelaria: 14,
    marmitaria: 15,
    petiscaria: 16,
    emporio: 17,
    mercado: 18,
    conveniencia: 19,
    hortifruti: 20,
    frigorifico: 21,
    acougue: 22,
    peixaria: 23
  }

  TIME_ZONE = "America/Sao_Paulo".freeze

  # Agendamento de pedidos: o padrão (disabled) mantém as lojas como sempre foram
  enum :scheduling_mode, { disabled: 0, delivery_and_pickup: 1, delivery_only: 2, pickup_only: 3 }, prefix: :scheduling
  SCHEDULING_MAX_DAYS_LIMIT = 30
  SCHEDULING_MIN_LEAD_MINUTES = 30
  SCHEDULING_MIN_SLOT_MINUTES = 5

  validates :scheduling_min_lead_minutes,
            numericality: { only_integer: true, greater_than_or_equal_to: SCHEDULING_MIN_LEAD_MINUTES, less_than_or_equal_to: SCHEDULING_MAX_DAYS_LIMIT * 1440 }
  validates :scheduling_max_days,
            numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: SCHEDULING_MAX_DAYS_LIMIT }
  validates :scheduling_slot_minutes,
            numericality: { only_integer: true, greater_than_or_equal_to: SCHEDULING_MIN_SLOT_MINUTES, less_than_or_equal_to: 720 }
  validate :scheduling_lead_within_horizon

  # A loja aceita agendar este tipo de pedido? (retirada = withdrawal)
  def scheduling_allows?(withdrawal)
    return false if scheduling_disabled?
    return true if scheduling_delivery_and_pickup?

    withdrawal ? scheduling_pickup_only? : scheduling_delivery_only?
  end

  def is_closed?
    !open_at?(Time.current)
  end

  # A loja está aberta em `time`? Mesma regra de is_closed?, para qualquer instante (usada nos horários agendados)
  def open_at?(time)
    now = time.in_time_zone(TIME_ZONE)

    # Schedules created by the migration can be active while all of their days
    # are disabled. In that state the legacy weekly configuration is still the
    # source of truth until the new schedule has at least one active day.
    active_schedule = effective_working_schedule
    return !closed_by_working_schedule?(active_schedule, now) if active_schedule

    # Fallback para config legada
    return false unless shop_schedule_config
    !closed_by_schedule_config?(now)
  end

  # Períodos de funcionamento do dia `date` como [abre, fecha] em segundos desde a meia-noite.
  # Se fecha <= abre, o período atravessa a meia-noite (e termina no dia seguinte).
  def schedule_periods_on(date)
    schedule = effective_working_schedule
    day_hash = if schedule
      day = schedule.days.find_by(day_of_week: date.wday)
      day&.active? ? { open: day.open, close: day.close, second_open: day.second_open, second_close: day.second_close } : nil
    elsif shop_schedule_config
      schedule_config_day(%w[sunday monday tuesday wednesday thursday friday saturday][date.wday])
    end
    return [] unless day_hash

    [ [ day_hash[:open], day_hash[:close] ], [ day_hash[:second_open], day_hash[:second_close] ] ]
      .select { |open, close| open && close }
      .map { |open, close| [ open.seconds_since_midnight.to_i, close.seconds_since_midnight.to_i ] }
  end

  private

  def blocked_shop_stays_closed
    errors.add(:approved, "não pode ser ligado em loja bloqueada") if approved? && blocked?
  end

  def admin_banner_valid
    return unless admin_banner.attached?

    errors.add(:admin_banner, "deve ser JPG, PNG ou WebP") unless ADMIN_BANNER_TYPES.include?(admin_banner.content_type)
    errors.add(:admin_banner, "deve ter no máximo 8 MB") if admin_banner.byte_size > ADMIN_BANNER_MAX_SIZE
  end

  def scheduling_lead_within_horizon
    return if scheduling_min_lead_minutes.blank? || scheduling_max_days.blank?
    return if scheduling_min_lead_minutes < scheduling_max_days * 1440

    errors.add(:scheduling_min_lead_minutes, "deve ser menor que a antecedência máxima")
  end

  def address_required_for_registration
    errors.add(:base, "Rua é obrigatória") if address_street.blank?
    errors.add(:base, "Número é obrigatório") if address_number.blank?
    errors.add(:base, "Bairro é obrigatório") if address_neighborhood.blank?
    errors.add(:base, "Cidade é obrigatória") if address_city.blank?
    errors.add(:base, "Estado (UF) é obrigatório") if address_state.blank?
  end

  def normalize_slug_value
    self.slug = slug.to_s.parameterize if slug.present?
  end

  def effective_working_schedule
    schedule = shop_working_schedules.find_by(active: true)
    schedule if schedule&.days&.any?(&:active?)
  end

  def generate_referral_code
    return if referral_code.present?

    loop do
      code = SecureRandom.alphanumeric(8).upcase
      unless Shop.exists?(referral_code: code)
        self.referral_code = code
        break
      end
    end
  end

  def closed_by_working_schedule?(schedule, now)
    today = schedule.days.find_by(day_of_week: now.wday)
    previous = schedule.days.find_by(day_of_week: (now.wday + 6) % 7)
    !schedule_open_now?(today, previous, now)
  end

  def closed_by_schedule_config?(now)
    days = %w[sunday monday tuesday wednesday thursday friday saturday]
    today = days[now.wday]
    previous = days[(now.wday + 6) % 7]
    today_schedule = schedule_config_day(today)
    previous_schedule = schedule_config_day(previous)

    !schedule_open_now?(today_schedule, previous_schedule, now)
  end

  def schedule_config_day(day)
    return nil unless shop_schedule_config.send("#{day}_active")

    {
      active: true,
      open: shop_schedule_config.send("#{day}_open"),
      close: shop_schedule_config.send("#{day}_close"),
      second_open: shop_schedule_config.send("#{day}_second_open"),
      second_close: shop_schedule_config.send("#{day}_second_close")
    }
  end

  def schedule_open_now?(today, previous, now)
    current_seconds = now.seconds_since_midnight

    if today && today[:active]
      return true if period_open?(today[:open], today[:close], current_seconds)
      return true if period_open?(today[:second_open], today[:second_close], current_seconds)
    end

    if previous && previous[:active]
      return true if period_continues_from_previous_day?(previous[:open], previous[:close], current_seconds)
      return true if period_continues_from_previous_day?(previous[:second_open], previous[:second_close], current_seconds)
    end

    false
  end

  def period_open?(opening, closing, current_seconds)
    return false unless opening && closing

    !outside_hours?(current_seconds, opening.seconds_since_midnight, closing.seconds_since_midnight)
  end

  def period_continues_from_previous_day?(opening, closing, current_seconds)
    return false unless opening && closing
    return false unless closing.seconds_since_midnight < opening.seconds_since_midnight

    current_seconds <= closing.seconds_since_midnight
  end

  def outside_hours?(current, open_s, close_s)
    if close_s < open_s
      # Atravessa meia-noite (ex: 22:00 → 06:00)
      current < open_s && current > close_s
    else
      current < open_s || current > close_s
    end
  end

  public

  def blocked? = blocked_at.present?

  # Sempre o mesmo dono (menor id); usa `users` já carregado na lista do super admin
  def main_owner = users.select(&:owner?).min_by(&:id)

  # Corpo do 403: app e conector dependem do `code`; o motivo do bloqueio nunca sai daqui
  def access_denied_json
    {
      error: blocked? ? "Sua loja está bloqueada. Fale com o suporte da Versa." : "Sua loja ainda não foi aprovada ou foi desativada.",
      code: "SHOP_UNAUTHORIZED",
      blocked: blocked?
    }
  end

  def total_earned_commissions
    earned_commissions.sum(:amount)
  end

  def pending_commission_balance
    earned_commissions.available.sum(:amount)
  end

  def block_commissions!(reason)
    update!(
      commissions_blocked: true,
      commissions_blocked_reason: reason,
      commissions_blocked_at: Time.current
    )
    generated_commissions.blockable.find_each do |commission|
      # with_lock relê a linha: a que foi paga nesse meio tempo não é suspensa
      commission.with_lock { commission.suspend! if commission.pending? || commission.available? }
    end
  end

  def unblock_commissions!
    update!(commissions_blocked: false, commissions_blocked_reason: nil, commissions_blocked_at: nil)
  end

  def current_cash_register
    cash_registers.where(closed_at: nil).first
  end

  def shop_status
    now = Time.current.in_time_zone("America/Sao_Paulo")
    active_schedule = effective_working_schedule
    if active_schedule
      today_day = active_schedule.days.find_by(day_of_week: now.wday)
      today_active = today_day&.active?
      today_open = today_day&.open
      today_close = today_day&.close
      today_second_open = today_day&.second_open
      today_second_close = today_day&.second_close
    else
      day = %w[sunday monday tuesday wednesday thursday friday saturday][now.wday]
      today_active = shop_schedule_config&.send("#{day}_active")
      today_open = shop_schedule_config&.send("#{day}_open")
      today_close = shop_schedule_config&.send("#{day}_close")
      today_second_open = shop_schedule_config&.send("#{day}_second_open")
      today_second_close = shop_schedule_config&.send("#{day}_second_close")
    end

    {
      is_open: !is_closed?,
      current_time: now.strftime("%H:%M"),
      timezone: "America/Sao_Paulo",
      today_open: today_active ? today_open&.strftime("%H:%M") : nil,
      today_close: today_active ? today_close&.strftime("%H:%M") : nil,
      today_second_open: today_active ? today_second_open&.strftime("%H:%M") : nil,
      today_second_close: today_active ? today_second_close&.strftime("%H:%M") : nil
    }
  end

  def mark_delinquent!
    update!(billing_delinquent: true, delinquent_since: Time.current)
  end

  def clear_delinquency!
    update!(billing_delinquent: false, delinquent_since: nil)
  end

  def can_receive_orders?
    !billing_delinquent?
  end

  def monthly_revenue(year, month)
    start_date = Date.new(year, month, 1).beginning_of_day
    end_date = start_date.end_of_month.end_of_day

    orders.reported_between(start_date, end_date)
          .where.not(status: :cancelled)
          .sum(:total_price) || 0
  end
end
