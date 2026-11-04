class CatalogGroupSerializer < ApplicationSerializer
  attributes :name, :active, :description, :priority, :catalog_category_id

  attribute :items do |object, params|
    items = params[:admin] ? object.catalog_items : object.catalog_items.active_only
    CatalogItemSerializer.new(items.order(priority: :asc, id: :asc), params: params).serializable_hash[:data]
  end
end
