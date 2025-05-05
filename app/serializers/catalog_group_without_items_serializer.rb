class CatalogGroupWithoutItemsSerializer < ApplicationSerializer
  attributes :name, :description, :priority

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_blob_url(object.image, host: ENV["BASE_URL"])
    end
  end
end
