class CatalogGroupSerializer < ApplicationSerializer
  attributes :name, :active, :description, :priority, :catalog_category_id

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_representation_url(object.image.variant(resize_to_limit: [ 1200, 1200 ], format: :webp, saver: { quality: 85 }), only_path: false)
    end
  end

  attribute :items do |object, params|
    items = params[:admin] ? object.catalog_items : object.catalog_items.active_only
    CatalogItemSerializer.new(items.order(priority: :asc), params: params).serializable_hash[:data]
  end
end
