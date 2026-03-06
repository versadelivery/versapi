class ShopSerializer < ApplicationSerializer
  attributes :cellphone, :name, :slug, :approved, :email, :whatsapp_order_confirmation_template

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_blob_url(object.image)
    end
  end

  attribute :catalog_groups do |object|
    groups = object.catalog_groups.active_only
    CatalogGroupSerializer.new(groups).serializable_hash[:data]
  end

  attribute :shop_delivery_config do |object|
    ShopDeliveryConfigSerializer.new(object.shop_delivery_config)
  end

  attribute :shop_payment_config do |object|
    ShopPaymentConfigSerializer.new(object.shop_payment_config)
  end

  attribute :shop_schedule_config do |object|
    ShopScheduleConfigSerializer.new(object.shop_schedule_config)
  end

  attribute :is_closed do |object|
    object.is_closed?
  end

  attribute :shop_status do |object|
    object.shop_status
  end
end
