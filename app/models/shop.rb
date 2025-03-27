class Shop < ApplicationRecord
  validates :name, presence: true, uniqueness: true
  validates :cellphone, presence: true, uniqueness: true

  has_many :users, dependent: :destroy
  has_many :catalog_groups, dependent: :destroy
end
