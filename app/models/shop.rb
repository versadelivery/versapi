class Shop < ApplicationRecord
  extend FriendlyId
  friendly_id :name, use: :slugged

  validates :name, presence: true, uniqueness: true
  validates :cellphone, presence: true, uniqueness: true, length: { minimum: 10 }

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
  has_one :shop_fiscal_config, dependent: :destroy
  has_one :shop_order_flow_config, dependent: :destroy
  has_many :shop_working_schedules, dependent: :destroy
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
    now = Time.current.in_time_zone("America/Sao_Paulo")

    active_schedule = shop_working_schedules.find_by(active: true)
    return closed_by_working_schedule?(active_schedule, now) if active_schedule

    # Fallback para config legada
    return true unless shop_schedule_config
    closed_by_schedule_config?(now)
  end

  private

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
    day = schedule.days.find_by(day_of_week: now.wday)
    return true if day.nil? || !day.active
    return true if day.open.nil? || day.close.nil?

    outside_hours?(now.seconds_since_midnight, day.open.seconds_since_midnight, day.close.seconds_since_midnight)
  end

  def closed_by_schedule_config?(now)
    day_of_week = now.strftime("%A").downcase

    return true unless shop_schedule_config.send("#{day_of_week}_active")

    open_time  = shop_schedule_config.send("#{day_of_week}_open")
    close_time = shop_schedule_config.send("#{day_of_week}_close")
    return true if open_time.nil? || close_time.nil?

    outside_hours?(now.seconds_since_midnight, open_time.seconds_since_midnight, close_time.seconds_since_midnight)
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
    generated_commissions.blockable.find_each(&:suspend!)
  end

  def unblock_commissions!
    update!(commissions_blocked: false, commissions_blocked_reason: nil, commissions_blocked_at: nil)
  end

  def current_cash_register
    cash_registers.where(closed_at: nil).first
  end

  def shop_status
    now = Time.current.in_time_zone("America/Sao_Paulo")
    active_schedule = shop_working_schedules.find_by(active: true)
    today_day = active_schedule&.days&.find_by(day_of_week: now.wday)

    {
      is_open: !is_closed?,
      current_time: now.strftime("%H:%M"),
      timezone: "America/Sao_Paulo",
      today_open: today_day&.active ? today_day.open&.strftime("%H:%M") : nil,
      today_close: today_day&.active ? today_day.close&.strftime("%H:%M") : nil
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
