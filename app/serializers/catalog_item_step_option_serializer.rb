class CatalogItemStepOptionSerializer < ApplicationSerializer
  attributes :name, :description, :price, :active

  attribute :image_url do |object, params|
    if (params[:admin] || params[:step_images]) && object.image.attached?
      Rails.application.routes.url_helpers.rails_representation_url(object.image.variant(resize_to_limit: [ 400, 400 ], format: :webp, saver: { quality: 80 }), only_path: false)
    end
  end

  # Só para o editor copiar a foto ao duplicar uma etapa
  attribute :image_signed_id, if: ->(_object, params) { params && params[:admin] } do |object|
    object.image.signed_id if object.image.attached?
  end
end
