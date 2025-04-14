class Shop < ApplicationRecord
  extend FriendlyId
  friendly_id :name, use: :slugged

  validates :name, presence: true, uniqueness: true
  validates :cellphone, presence: true, uniqueness: true, length: { minimum: 10 }

  has_many :users, dependent: :destroy
  has_many :catalog_groups, dependent: :destroy

  has_one_attached :image
end
