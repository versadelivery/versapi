class CatalogCategorySerializer < ApplicationSerializer
  attributes :name, :description, :priority, :active,
             :sunday_active, :monday_active, :tuesday_active, :wednesday_active, :thursday_active, :friday_active, :saturday_active

  attribute :groups do |object, params|
    groups = object.catalog_groups
    groups = groups.active_only if params[:admin] != true
    CatalogGroupSerializer.new(groups, params: params).serializable_hash[:data]
  end
end
