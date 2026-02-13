class ReducedShopSerializer < ApplicationSerializer
  attributes :id, :cellphone, :name, :slug, :address, :description, :email, :approved, :whatsapp_order_confirmation_template

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_blob_url(object.image)
    end
  end
end
