class CatalogItemSerializer < ApplicationSerializer
  attributes :name, :description, :item_type, :unit_of_measurement, :price, :price_with_discount, :measure_interval, :min_weight, :max_weight, :priority

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_blob_url(object.image, host: ENV["BASE_URL"])
    end
  end
end
