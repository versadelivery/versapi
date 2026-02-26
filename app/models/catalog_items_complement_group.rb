class CatalogItemsComplementGroup < ApplicationRecord
  belongs_to :catalog_item
  belongs_to :catalog_complement_group
end
