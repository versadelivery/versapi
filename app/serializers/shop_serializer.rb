class ShopSerializer < ApplicationSerializer
  attributes :cellphone, :name, :slug

  attribute :catalog_groups do |object|
    CatalogGroupSerializer.new(object.catalog_groups)
  end
end
