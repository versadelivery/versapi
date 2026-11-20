class User < ApplicationRecord
  belongs_to :shop

  # deleting a user keeps the shop history (orders, table sessions) instead of hitting the FK
  has_many :created_orders, class_name: "Order", foreign_key: :created_by_user_id, dependent: :nullify, inverse_of: :created_by_user
  has_many :delivered_orders, class_name: "Order", foreign_key: :delivery_person_user_id, dependent: :nullify, inverse_of: :delivery_person_user
  has_many :opened_table_sessions, class_name: "TableSession", foreign_key: :opened_by_id, dependent: :nullify, inverse_of: :opened_by
  has_many :closed_table_sessions, class_name: "TableSession", foreign_key: :closed_by_id, dependent: :nullify, inverse_of: :closed_by
  has_many :default_delivery_shops, class_name: "Shop", foreign_key: :default_delivery_person_id, dependent: :nullify, inverse_of: :default_delivery_person

  has_secure_password

  enum :role, {
    owner: 0,
    employee: 2,
    delivery_man: 3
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
    "gerente" => PERMISSION_KEYS
  }.freeze

  DEFAULT_EMPLOYEE_PERMISSIONS = ROLE_PERMISSION_PRESETS["atendimento"].freeze

  validates :name, presence: true
  validates :email, presence: true, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :role, presence: true
  validates :password, presence: true, length: { minimum: 6 }, on: :create
  validate :permissions_must_be_known
  validate :employee_permissions_must_include_base_access

  before_validation :normalize_email

  scope :with_email, ->(email) { where("LOWER(BTRIM(email)) = ?", email.to_s.strip.downcase) }

  def normalize_email
    self.email = email.strip.downcase if email.present?
  end

  before_validation :normalize_permissions

  class << self
    def authenticate_with_token(token)
      return nil unless token

      result = Auth::Jwt::DecodeToken.call(token: token)
      return nil unless result.success?

      find_by(id: result.decoded_token.first["user_id"])
    end
  end

  def can?(permission)
    return true if owner?

    effective_permissions.include?(permission.to_s)
  end

  def effective_permissions
    return PERMISSION_KEYS if owner?
    return DEFAULT_EMPLOYEE_PERMISSIONS if employee? && permissions.nil?

    Array(permissions).map(&:to_s)
  end

  def permission_profile
    normalized_permissions = effective_permissions.sort
    ROLE_PERMISSION_PRESETS.find { |_profile, keys| keys.sort == normalized_permissions }&.first || "custom"
  end

  def serialized_permissions
    effective_permissions
  end

  private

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
