class CatalogCategory < ApplicationRecord
  belongs_to :shop
  has_many :catalog_groups, -> { order(priority: :desc, created_at: :asc) }, dependent: :nullify

  scope :active_only, -> { where(active: true) }

  validates :name, presence: true, uniqueness: { scope: :shop_id }
  validates :priority, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
