class CatalogGroup < ApplicationRecord
  belongs_to :shop
  belongs_to :catalog_category, optional: true

  # Grupos de uma categoria desativada não aparecem na vitrine (nem quando nenhuma categoria está ativa)
  scope :in_active_category, -> { left_joins(:catalog_category).where("catalog_categories.id IS NULL OR catalog_categories.active = TRUE") }
  has_one_attached :image
  has_many :catalog_items, dependent: :destroy

  scope :active_only, -> { where(active: true) }

  validates :name, presence: true, uniqueness: { scope: :shop_id }
  validates :priority, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
end
