class IngredientSerializer < ApplicationSerializer
  attributes :name, :in_stock

  attribute :catalog_items_count do |object|
    object.catalog_items.count
  end
end
