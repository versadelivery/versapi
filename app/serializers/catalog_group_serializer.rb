class CatalogGroupSerializer < ApplicationSerializer
  attributes :name, :active, :description, :priority, :catalog_category_id

  attribute :items do |object, params|
    items = params[:admin] ? object.catalog_items : object.catalog_items.in_catalog
    CatalogItemSerializer.new(items.includes(:free_delivery_neighborhoods, catalog_item_steps: { catalog_item_step_options: { image_attachment: :blob } }).order(priority: :asc, id: :asc), params: params).serializable_hash[:data]
  end
end
