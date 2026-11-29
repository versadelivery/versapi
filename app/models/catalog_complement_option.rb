class CatalogComplementOption < ApplicationRecord
  belongs_to :catalog_complement_group

  validates :name, presence: true
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }

  before_create { self.position = (catalog_complement_group.catalog_complement_options.maximum(:position) || 0) + 1 if position.to_i.zero? }
end
