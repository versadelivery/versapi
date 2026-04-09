class CatalogGroupSerializer < ApplicationSerializer
  attributes :name, :active, :description, :priority

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_blob_url(object.image)
    end
  end

  attribute :items do |object, params|
    items = params[:admin] ? object.catalog_items : object.catalog_items.active_only
    CatalogItemSerializer.new(items.order(priority: :desc)).serializable_hash[:data]
  end
end
