class ReducedShopSerializer < ApplicationSerializer
  attributes :id, :cellphone, :name, :slug, :address, :description, :email, :approved

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_blob_url(object.image)
    end
  end
end
