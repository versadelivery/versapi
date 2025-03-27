class CatalogGroup < ApplicationRecord
  belongs_to :shop
  has_one_attached :image

  validates :name, presence: true
  validates :priority, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
