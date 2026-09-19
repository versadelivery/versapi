class CatalogCategorySerializer < ApplicationSerializer
  attributes :name, :description, :priority, :active

  attribute :groups do |object, params|
    groups = object.catalog_groups
    groups = groups.active_only if params[:admin] != true
    CatalogGroupSerializer.new(groups, params: params).serializable_hash[:data]
  end
end
