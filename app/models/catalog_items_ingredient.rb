class CatalogItemsIngredient < ApplicationRecord
  belongs_to :catalog_item
  belongs_to :ingredient
end
