class CatalogItemStepOption < ApplicationRecord
  belongs_to :catalog_item_step

  validates :name, presence: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }
end
