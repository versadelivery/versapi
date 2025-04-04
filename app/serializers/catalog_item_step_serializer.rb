class CatalogItemStepSerializer < ApplicationSerializer
  attributes :name

  attribute :options do |object|
    object.catalog_item_step_options.map do |option|
      CatalogItemStepOptionSerializer.new(option)
    end
  end
end
