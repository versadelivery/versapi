class CatalogItemStepOption < ApplicationRecord
  belongs_to :catalog_item_step

  validates :name, presence: true
end
