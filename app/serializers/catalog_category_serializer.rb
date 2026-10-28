class CatalogCategorySerializer < ApplicationSerializer
  attributes :name, :description, :priority, :active,
             :sunday_active, :monday_active, :tuesday_active, :wednesday_active, :thursday_active, :friday_active, :saturday_active

  # a listagem do admin e a vitrine nao usam os grupos aninhados: pedem with_groups: false
  attribute :groups, if: proc { |_object, params| params[:with_groups] != false } do |object, params|
    groups = object.catalog_groups
    groups = groups.active_only if params[:admin] != true
    CatalogGroupSerializer.new(groups, params: params).serializable_hash[:data]
  end
end
