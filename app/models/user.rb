class User < ApplicationRecord
  belongs_to :shop

  has_secure_password

  enum :role, {
    owner: 0,
    manager: 1,
    employee: 2,
    delivery_man: 3
  }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :role, presence: true
  validates :password, presence: true, length: { minimum: 6 }, on: :create

  class << self
    def authenticate_with_token(token)
      return nil unless token

      result = Auth::Jwt::DecodeToken.call(token: token)
      return nil unless result.success?

      find_by(id: result.decoded_token.first["user_id"])
    end
  end
end
