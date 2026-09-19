class CatalogGroup < ApplicationRecord
  belongs_to :shop
  belongs_to :catalog_category, optional: true
  has_one_attached :image
  has_many :catalog_items, dependent: :destroy

  scope :active_only, -> { where(active: true) }

  validates :name, presence: true, uniqueness: { scope: :shop_id }
  validates :priority, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
end
