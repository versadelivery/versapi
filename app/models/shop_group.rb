class ShopGroup < ApplicationRecord
  extend FriendlyId
  friendly_id :name, use: [ :slugged, :history ]

  MAX_AUTO_SHOPS = 3

  RESERVED_SLUGS = %w[
    account-deletion admin api assets auth avaliar dashboard delivery downloads
    edit forgot-password images index javascripts login logout new pedidos
    pending-approval privacidade rails register reset-password robots session
    sitemap stylesheets super-admin termos users
  ].freeze

  enum :status, { active: 0, suspended: 1 }

  has_many :shops, -> { order(:display_order, :id) }, foreign_key: :group_id, inverse_of: :group, dependent: :destroy
  has_many :group_memberships, foreign_key: :group_id, inverse_of: :group, dependent: :destroy
  has_many :masters, through: :group_memberships, source: :user
  has_many :users, foreign_key: :group_id, inverse_of: :group, dependent: :destroy
  has_many :customers, foreign_key: :group_id, inverse_of: :group, dependent: :destroy
  has_many :customer_addresses, foreign_key: :group_id, inverse_of: :group, dependent: :destroy
  has_many :orders, foreign_key: :group_id, inverse_of: :group, dependent: :destroy

  has_one :shop_billing_config, foreign_key: :group_id, inverse_of: :group, dependent: :destroy
  has_one :shop_reseller_config, foreign_key: :group_id, inverse_of: :group, dependent: :destroy
  has_many :monthly_charges, foreign_key: :group_id, inverse_of: :group, dependent: :destroy

  belongs_to :referred_by_group, class_name: "ShopGroup", optional: true
  has_many :referrals, class_name: "ShopGroup", foreign_key: :referred_by_group_id, dependent: :nullify
  has_many :earned_commissions, class_name: "Commission", foreign_key: :referrer_group_id, dependent: :destroy
  has_many :generated_commissions, class_name: "Commission", foreign_key: :referred_group_id, dependent: :destroy
  has_many :commission_payouts, foreign_key: :group_id, inverse_of: :group, dependent: :destroy

  scope :delinquent, -> { where(billing_delinquent: true) }
  scope :active_billing, -> { joins(:shop_billing_config).where(shop_billing_configs: { billing_active: true }) }

  validates :name, presence: true
  validates :slug,
            presence: true,
            uniqueness: { case_sensitive: false },
            length: { in: 3..60 },
            format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/, message: "deve conter apenas letras minúsculas, números e hífens" },
            exclusion: { in: RESERVED_SLUGS, message: "não está disponível" }

  before_validation :normalize_slug_value
  before_create :generate_referral_code

  def should_generate_new_friendly_id?
    slug.blank?
  end

  def active_shops
    shops.where.not(status: :archived)
  end

  def active_shops_count
    shops.loaded? ? shops.count { |s| !s.archived? } : active_shops.count
  end

  def published_shops
    shops.where(status: :published, approved: true, blocked_at: nil)
  end

  def published_shops_count
    if shops.loaded?
      shops.count { |s| s.published? && s.approved? && !s.blocked? }
    else
      published_shops.count
    end
  end

  def next_shop_requires_approval?
    active_shops_count >= MAX_AUTO_SHOPS
  end

  def primary_shop
    if shops.loaded?
      shops.min_by { |s| [ s.display_order, s.id ] }
    else
      shops.order(:display_order, :id).first
    end
  end

  def main_owner
    if masters.loaded?
      masters.min_by(&:id)
    else
      masters.order(:id).first || users.owner.order(:id).first
    end
  end

  def mark_delinquent!
    now = Time.current
    update!(billing_delinquent: true, delinquent_since: now)
    shops.update_all(billing_delinquent: true, delinquent_since: now)
  end

  def clear_delinquency!
    update!(billing_delinquent: false, delinquent_since: nil)
    shops.update_all(billing_delinquent: false, delinquent_since: nil)
  end

  def can_receive_orders?
    active? && !billing_delinquent?
  end

  def block_commissions!(reason)
    now = Time.current
    update!(
      commissions_blocked: true,
      commissions_blocked_reason: reason,
      commissions_blocked_at: now
    )
    shops.update_all(
      commissions_blocked: true,
      commissions_blocked_reason: reason,
      commissions_blocked_at: now
    )
    generated_commissions.blockable.find_each do |commission|
      # with_lock relê a linha: a que foi paga nesse meio tempo não é suspensa
      commission.with_lock { commission.suspend! if commission.pending? || commission.available? }
    end
  end

  def unblock_commissions!
    update!(commissions_blocked: false, commissions_blocked_reason: nil, commissions_blocked_at: nil)
    shops.update_all(commissions_blocked: false, commissions_blocked_reason: nil, commissions_blocked_at: nil)
  end

  def total_earned_commissions
    earned_commissions.sum(:amount)
  end

  def pending_commission_balance
    earned_commissions.available.sum(:amount)
  end

  def monthly_revenue(year, month)
    start_date = Date.new(year, month, 1).beginning_of_day
    end_date = start_date.end_of_month.end_of_day

    orders.reported_between(start_date, end_date)
          .where.not(status: :cancelled)
          .sum(:total_price) || 0
  end

  def shops_revenue_breakdown(year, month)
    start_date = Date.new(year, month, 1).beginning_of_day
    end_date = start_date.end_of_month.end_of_day

    shops.order(:display_order, :id).map do |shop|
      billed = shop.orders
                   .reported_between(start_date, end_date)
                   .where.not(status: :cancelled)
                   .sum(:total_price)

      awaiting_pix = shop.orders
                         .where(created_at: start_date..end_date)
                         .where(paid_at: nil)
                         .where.not(status: [ :cancelled, :delivered ])
                         .where(
                           "payment_method = :asaas_pix OR (payment_method = :manual_pix AND manual_pix_payment_moment = :on_order)",
                           asaas_pix: Order.payment_methods[:asaas_pix],
                           manual_pix: Order.payment_methods[:manual_pix],
                           on_order: ShopPaymentConfig.manual_pix_payment_moments[:on_order]
                         )
                         .sum(:total_price)

      {
        shop_id: shop.id,
        shop_name: shop.name,
        revenue: (billed + awaiting_pix).to_f.round(2)
      }
    end
  end

  private

  def normalize_slug_value
    self.slug = slug.to_s.parameterize if slug.present?
  end

  def generate_referral_code
    return if referral_code.present?

    loop do
      code = SecureRandom.alphanumeric(8).upcase
      unless ShopGroup.exists?(referral_code: code)
        self.referral_code = code
        break
      end
    end
  end
end
