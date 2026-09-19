class ShopSerializer < ApplicationSerializer
  attributes :cellphone, :name, :slug, :approved, :email, :whatsapp_order_confirmation_template,
             :welcome_message, :banner_text, :banner_active, :header_color, :background_color, :group_color, :catalog_layout, :accent_color, :business_category

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_representation_url(object.image.variant(resize_to_limit: [ 1200, 1200 ], format: :webp, saver: { quality: 85 }), only_path: false)
    end
  end

  attribute :catalog_groups do |object|
    groups = object.catalog_groups.active_only
    CatalogGroupSerializer.new(groups).serializable_hash[:data]
  end

  attribute :catalog_categories do |object|
    categories = object.catalog_categories.active_only
    CatalogCategorySerializer.new(categories, params: { admin: false }).serializable_hash[:data]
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

  attribute :reviews_summary do |object|
    reviews = object.order_reviews
    {
      average_rating: reviews.any? ? reviews.average(:rating).to_f.round(1) : nil,
      total_count: reviews.count,
      positive_count: reviews.positive.count
    }
  end
end
