class CatalogItemPrepareMethod < ApplicationRecord
  belongs_to :catalog_item

  validates :name, presence: true
end
