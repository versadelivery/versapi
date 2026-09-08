class CatalogComplementOption < ApplicationRecord
  belongs_to :catalog_complement_group

  validates :name, presence: true
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }
end
