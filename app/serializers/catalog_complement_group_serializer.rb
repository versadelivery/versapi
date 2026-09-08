class CatalogComplementGroupSerializer < ApplicationSerializer
  attributes :name

  attribute :options do |object|
    object.catalog_complement_options.map do |option|
      {
        id: option.id,
        name: option.name,
        price: option.price.to_f
      }
    end
  end
end
