class Shop < ApplicationRecord
  extend FriendlyId
  friendly_id :name, use: :slugged

  validates :name, presence: true, uniqueness: true
  validates :cellphone, presence: true, uniqueness: true, length: { minimum: 10 }

  has_one :shop_delivery_config, dependent: :destroy
  has_one :shop_payment_config, dependent: :destroy
  has_one :shop_schedule_config, dependent: :destroy
  has_one :shop_billing_config, dependent: :destroy
  has_one :shop_fiscal_config, dependent: :destroy
  has_one :shop_order_flow_config, dependent: :destroy
  has_many :users, dependent: :destroy
  has_many :catalog_groups, dependent: :destroy
  has_many :catalog_complement_groups, dependent: :destroy
  has_many :ingredients, dependent: :destroy

  has_many :cash_registers, dependent: :destroy
  has_many :monthly_charges, dependent: :destroy
  has_many :coupons, dependent: :destroy
  has_many :orders, dependent: :destroy
  has_many :fiscal_notes, dependent: :destroy
  has_many :order_reviews, dependent: :destroy
  has_many :customer_profiles, dependent: :destroy
  has_many :tables, dependent: :destroy
  has_many :table_sessions, dependent: :destroy

  scope :delinquent, -> { where(billing_delinquent: true) }
  scope :active_billing, -> { joins(:shop_billing_config).where(shop_billing_configs: { billing_active: true }) }

  belongs_to :default_delivery_person, class_name: "User", optional: true

  has_one_attached :image

  enum :catalog_layout, { list: 0, grid: 1 }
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
    conveniencia: 19
  }

  def is_closed?
    return true unless shop_schedule_config

    # Força o uso do timezone de Brasília
    now = Time.current.in_time_zone("America/Sao_Paulo")
    day_of_week = now.strftime("%A").downcase

    # Verifica se hoje está ativo
    active_field = "#{day_of_week}_active"
    return true unless shop_schedule_config.send(active_field)

    open_field = "#{day_of_week}_open"
    close_field = "#{day_of_week}_close"

    open_time = shop_schedule_config.send(open_field)
    close_time = shop_schedule_config.send(close_field)

    return true if open_time.nil? || close_time.nil?

    # Converter para segundos desde meia-noite para comparação mais precisa
    current_seconds = now.seconds_since_midnight
    open_seconds = open_time.seconds_since_midnight
    close_seconds = close_time.seconds_since_midnight


    # Se close_seconds < open_seconds, significa que fecha no dia seguinte
    if close_seconds < open_seconds
      # Horário que atravessa meia-noite (ex: 22:00 às 06:00)
      is_closed = current_seconds < open_seconds && current_seconds > close_seconds
    else
      # Horário normal (ex: 08:00 às 18:00)
      is_closed = current_seconds < open_seconds || current_seconds > close_seconds
    end
    is_closed
  end

  def current_cash_register
    cash_registers.where(closed_at: nil).first
  end

  def shop_status
    {
      is_open: !is_closed?,
      current_time: Time.current.in_time_zone("America/Sao_Paulo").strftime("%H:%M"),
      timezone: "America/Sao_Paulo"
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

    orders.where(paid_at: start_date..end_date)
          .where.not(status: :cancelled)
          .sum(:total_price) || 0
  end
end
