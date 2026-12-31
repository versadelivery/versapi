class User < ApplicationRecord
  belongs_to :group, class_name: "ShopGroup", inverse_of: :users
  belongs_to :shop, optional: true

  has_many :group_memberships, dependent: :destroy
  has_many :shop_memberships, dependent: :destroy
  has_many :member_shops, through: :shop_memberships, source: :shop

  # deleting a user keeps the shop history (orders, table sessions) instead of hitting the FK
  has_many :created_orders, class_name: "Order", foreign_key: :created_by_user_id, dependent: :nullify, inverse_of: :created_by_user
  has_many :delivered_orders, class_name: "Order", foreign_key: :delivery_person_user_id, dependent: :nullify, inverse_of: :delivery_person_user
  has_many :opened_table_sessions, class_name: "TableSession", foreign_key: :opened_by_id, dependent: :nullify, inverse_of: :opened_by
  has_many :closed_table_sessions, class_name: "TableSession", foreign_key: :closed_by_id, dependent: :nullify, inverse_of: :closed_by
  has_many :default_delivery_shops, class_name: "Shop", foreign_key: :default_delivery_person_id, dependent: :nullify, inverse_of: :default_delivery_person

  has_secure_password validations: false

  attr_accessor :skip_default_membership

  enum :role, {
    owner: 0,
    manager: 1,
    employee: 2,
    delivery_man: 3,
    external_delivery_man: 4
  }

  PERMISSION_KEYS = [
    "app.access",
    "orders.view",
    "orders.manage",
    "pdv.manage",
    "customers.manage",
    "tables.manage",
    "cash_register.manage",
    "catalog.manage",
    "marketing.manage",
    "reports.view",
    "settings.manage",
    "users.manage",
    "finance.view"
  ].freeze

  MANAGER_PERMISSION_KEYS = (PERMISSION_KEYS - [ "finance.view" ]).freeze

  ROLE_PERMISSION_PRESETS = {
    "garcom" => [
      "app.access",
      "orders.view",
      "orders.manage",
      "tables.manage"
    ],
    "cozinheiro" => [
      "app.access",
      "orders.view",
      "orders.manage"
    ],
    "caixa" => [
      "app.access",
      "orders.view",
      "pdv.manage",
      "cash_register.manage",
      "customers.manage"
    ],
    "atendimento" => [
      "app.access",
      "orders.view",
      "orders.manage",
      "customers.manage",
      "pdv.manage"
    ],
    "estoque" => [
      "app.access",
      "catalog.manage"
    ],
    "gerente" => MANAGER_PERMISSION_KEYS
  }.freeze

  DEFAULT_EMPLOYEE_PERMISSIONS = ROLE_PERMISSION_PRESETS["atendimento"].freeze

  validates :name, presence: true
  validates :email, presence: true, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }, if: :app_access?
  validates :role, presence: true
  validates :phone, length: { maximum: 20 }, allow_blank: true
  validates :password, presence: true, length: { minimum: 6 }, if: :password_required?
  validates :password, length: { minimum: 6 }, allow_blank: true, if: -> { app_access? && password.present? }
  validates :password, confirmation: true, allow_blank: true, if: -> { app_access? && password.present? }
  validate :permissions_must_be_known
  validate :employee_permissions_must_include_base_access
  validate :shop_belongs_to_same_group

  before_validation :ensure_group_from_shop
  before_validation :clear_credentials_for_external_delivery_man
  before_validation :normalize_email
  before_validation :normalize_phone
  before_validation :normalize_permissions

  after_create :ensure_default_membership, unless: :skip_default_membership

  scope :with_email, ->(email) { where("LOWER(BTRIM(email)) = ?", email.to_s.strip.downcase) }
  scope :deliverers, -> { where(role: [ :delivery_man, :external_delivery_man ]) }

  def app_access?
    !external_delivery_man?
  end

  def deliverer?
    delivery_man? || external_delivery_man?
  end

  def master?
    return true if owner?
    return false if group_id.blank?

    if group_memberships.loaded?
      group_memberships.any? { |m| m.group_id == group_id && m.master? }
    else
      group_memberships.where(group_id: group_id, role: :master).exists?
    end
  end

  def accessible_shops
    return Shop.none if group_id.blank?

    if master?
      Shop.where(group_id: group_id).ordered
    else
      Shop.where(id: shop_memberships.select(:shop_id), group_id: group_id).ordered
    end
  end

  def accessible_shop_ids
    accessible_shops.pluck(:id)
  end

  def membership_for(target_shop)
    return nil if target_shop.blank?

    target_id = target_shop.is_a?(Shop) ? target_shop.id : target_shop.to_i
    if shop_memberships.loaded?
      shop_memberships.find { |m| m.shop_id == target_id }
    else
      shop_memberships.find_by(shop_id: target_id)
    end
  end

  def can_access_shop?(target_shop)
    return false if target_shop.blank? || group_id.blank?
    return false unless target_shop.group_id == group_id
    return true if master?

    membership_for(target_shop).present?
  end

  def role_for_shop(target_shop)
    return "master" if master?

    membership_for(target_shop)&.role || role
  end

  def permissions_for_shop(target_shop)
    return PERMISSION_KEYS if master?

    membership = membership_for(target_shop)
    return membership.effective_permissions if membership.present?

    effective_permissions
  end

  def default_accessible_shop
    shops = accessible_shops.to_a
    return nil if shops.empty?

    if shop_id.present?
      legacy = shops.find { |s| s.id == shop_id }
      return legacy if legacy&.approved? && !legacy.blocked?
    end

    shops.find { |s| s.approved? && !s.blocked? } ||
      shops.find { |s| s.id == shop_id } ||
      shops.first
  end

  def deliverer_for?(target_shop)
    return false if target_shop.blank?

    shop_memberships.where(
      shop_id: target_shop.id,
      role: [ ShopMembership.roles[:delivery_man], ShopMembership.roles[:external_delivery_man] ]
    ).exists?
  end

  def normalize_email
    self.email = email.present? ? email.strip.downcase : nil
  end

  def normalize_phone
    self.phone = phone.to_s.strip.presence
  end

  class << self
    def authenticate_with_token(token)
      return nil unless token

      result = Auth::Jwt::DecodeToken.call(token: token)
      return nil unless result.success?

      user = find_by(id: result.decoded_token.first["user_id"])
      return nil unless user&.app_access?

      user
    end
  end

  def can?(permission, shop: nil)
    return true if master?

    if shop.present?
      return false unless can_access_shop?(shop)

      return permissions_for_shop(shop).include?(permission.to_s)
    end

    effective_permissions.include?(permission.to_s)
  end

  def effective_permissions
    return PERMISSION_KEYS if master?
    return MANAGER_PERMISSION_KEYS if manager?
    return DEFAULT_EMPLOYEE_PERMISSIONS if employee? && permissions.nil?

    Array(permissions).map(&:to_s)
  end

  def permission_profile(target_shop = nil)
    return "gerente" if master?

    normalized_permissions = (target_shop ? permissions_for_shop(target_shop) : effective_permissions).sort
    ROLE_PERMISSION_PRESETS.find { |_profile, keys| keys.sort == normalized_permissions }&.first || "custom"
  end

  def serialized_permissions(target_shop = nil)
    target_shop ? permissions_for_shop(target_shop) : effective_permissions
  end

  private

  def ensure_group_from_shop
    self.group ||= shop.group if shop.present?
  end

  def shop_belongs_to_same_group
    return if shop.blank? || group_id.blank?
    return if shop.group_id == group_id

    errors.add(:shop_id, "deve pertencer ao mesmo grupo do usuário")
  end

  def ensure_default_membership
    if owner?
      group_memberships.find_or_create_by!(group_id: group_id, role: :master) if group_id.present?
    elsif shop_id.present?
      shop_memberships.find_or_create_by!(shop_id: shop_id) do |membership|
        membership.role = role
        membership.permissions = employee? ? permissions : nil
      end
    end
  end

  def password_required?
    app_access? && (new_record? || password_digest.blank?)
  end

  def clear_credentials_for_external_delivery_man
    return unless external_delivery_man?

    self.email = nil
    self.password = nil
    self.password_confirmation = nil
    self.password_digest = nil
    self.reset_password_token = nil
    self.reset_password_sent_at = nil
    self.permissions = nil
  end

  def normalize_permissions
    return if permissions.nil?

    self.permissions = Array(permissions).map(&:to_s).reject(&:blank?).uniq
  end

  def permissions_must_be_known
    return if permissions.nil?

    invalid_permissions = Array(permissions).map(&:to_s) - PERMISSION_KEYS
    return if invalid_permissions.empty?

    errors.add(:permissions, "contém permissões inválidas")
  end

  def employee_permissions_must_include_base_access
    return unless employee?
    return if permissions.nil?
    return if effective_permissions.include?("app.access")

    errors.add(:permissions, "precisa incluir acesso ao app")
  end
end
