class CatalogItemStepSerializer < ApplicationSerializer
  attributes :name, :required

  attribute :options do |object|
    CatalogItemStepOptionSerializer.new(object.catalog_item_step_options)
  end
end
