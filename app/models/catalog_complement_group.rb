class CatalogComplementGroup < ApplicationRecord
  belongs_to :shop
  has_many :catalog_complement_options, -> { order(:position, :id) }, dependent: :destroy
  has_many :catalog_items_complement_groups, dependent: :destroy
  has_many :catalog_items, through: :catalog_items_complement_groups

  accepts_nested_attributes_for :catalog_complement_options, allow_destroy: true

  validates :name, presence: true
end
