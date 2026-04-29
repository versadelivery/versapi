class Customer < ApplicationRecord
  has_secure_password
  has_many :orders
  belongs_to :created_by_shop, class_name: "Shop", optional: true

  scope :active, -> { where(blocked: false) }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, presence: true, length: { minimum: 6 }, on: :create
  validates :cellphone, presence: true, uniqueness: true, length: { minimum: 10 }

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
end
