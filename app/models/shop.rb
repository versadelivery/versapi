class Shop < ApplicationRecord
  validates :name, presence: true, uniqueness: true
  validates :cellphone, presence: true, uniqueness: { case_sensitive: false }

  has_many :shop_users, dependent: :destroy
end
