class Customer < ApplicationRecord
  has_secure_password

  belongs_to :group, class_name: "ShopGroup", inverse_of: :customers
  belongs_to :created_by_shop, class_name: "Shop", optional: true
  has_many :orders
  has_many :customer_addresses, dependent: :destroy

  scope :active, -> { where(blocked: false) }
  scope :for_group, ->(group_or_id) { where(group_id: group_or_id.is_a?(ShopGroup) ? group_or_id.id : group_or_id) }

  # Um único formato de celular (só dígitos) e e-mail normalizado por grupo
  before_validation :ensure_group
  before_validation :normalize_email
  before_validation :normalize_cellphone

  TEMP_EMAIL_SUFFIX = "@temp.com".freeze

  # Cliente criado só com o telefone (pedido do site ou do PDV), ainda sem conta com e-mail e senha de verdade
  def temp_email?
    email.to_s.end_with?(TEMP_EMAIL_SUFFIX)
  end

  validates :name, presence: true
  validates :email, presence: true, uniqueness: { scope: :group_id, case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, presence: true, length: { minimum: 6 }, on: :create
  validates :cellphone, presence: true, uniqueness: { scope: :group_id }, length: { minimum: 10 }

  class << self
    def authenticate_with_token(token)
      return nil unless token

      result = Auth::Jwt::DecodeToken.call(token: token)
      return nil unless result.success?

      customer = find_by(id: result.decoded_token.first["customer_id"])
      return nil if customer&.blocked?

      customer
    end
  end

  private

  def ensure_group
    self.group ||= created_by_shop&.group
  end

  def normalize_email
    self.email = email.to_s.strip.downcase.presence if email_changed?
  end

  def normalize_cellphone
    self.cellphone = cellphone.to_s.gsub(/\D/, "").presence if cellphone_changed?
  end
end
