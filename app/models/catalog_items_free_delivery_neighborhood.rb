class CatalogItemsFreeDeliveryNeighborhood < ApplicationRecord
  belongs_to :catalog_item
  belongs_to :shop_delivery_neighborhood
end
