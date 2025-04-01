class CatalogGroupSerializer < ApplicationSerializer
  attributes :name, :description, :priority

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_blob_url(object.image, host: ENV["BASE_URL"])
    end
  end

  attribute :items do |object|
    object.catalog_items.map do |item|
      CatalogItemSerializer.new(item)
    end
  end
end
