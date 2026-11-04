class CatalogCategorySerializer < ApplicationSerializer
  attributes :name, :description, :priority, :active,
             :sunday_active, :monday_active, :tuesday_active, :wednesday_active, :thursday_active, :friday_active, :saturday_active

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_representation_url(object.image.variant(resize_to_limit: [ 600, 600 ], format: :webp, saver: { quality: 85 }), only_path: false)
    end
  end

  # a listagem do admin e a vitrine nao usam os grupos aninhados: pedem with_groups: false
  attribute :groups, if: proc { |_object, params| params[:with_groups] != false } do |object, params|
    groups = object.catalog_groups
    groups = groups.active_only if params[:admin] != true
    CatalogGroupSerializer.new(groups, params: params).serializable_hash[:data]
  end
end
