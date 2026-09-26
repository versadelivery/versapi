class CatalogItemExtra < ApplicationRecord
  belongs_to :catalog_item
  has_many :order_item_extras, dependent: :nullify

  validates :name, presence: true
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }
end
