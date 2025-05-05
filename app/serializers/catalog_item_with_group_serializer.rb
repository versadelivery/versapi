class CatalogItemWithGroupSerializer < ApplicationSerializer
  attributes :name, :description, :item_type, :price, :price_with_discount, :measure_interval, :min_weight, :max_weight, :priority

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_blob_url(object.image, host: ENV["BASE_URL"])
    end
  end

  attribute :group do |object|
    CatalogGroupWithoutItemsSerializer.new(object.catalog_group)
  end

  attribute :extra do |object|
    CatalogItemExtraSerializer.new(object.catalog_item_extras)
  end

  attribute :prepare_method do |object|
    CatalogItemPrepareMethodSerializer.new(object.catalog_item_prepare_methods)
  end

  attribute :steps do |object|
    CatalogItemStepSerializer.new(object.catalog_item_steps)
  end
end
