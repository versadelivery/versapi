class ShopSerializer < ApplicationSerializer
  attributes :id, :group_id, :status, :display_order, :address, :scheduling_mode, :scheduling_min_lead_minutes, :scheduling_max_days, :scheduling_slot_minutes,
             :cellphone, :name, :slug, :approved, :email, :whatsapp_order_confirmation_template,
             :welcome_message, :banner_text, :banner_active, :header_color, :background_color, :group_color, :catalog_layout, :accent_color, :status_text_color, :business_category

  attribute :group_slug do |object|
    object.group&.slug
  end

  attribute :group_name do |object|
    object.group&.name
  end

  attribute :published_shops_count do |object|
    object.published_shops_count
  end

  attribute :is_multishop do |object|
    object.is_multishop?
  end

  attribute :billing_delinquent do |object|
    object.billing_delinquent?
  end

  attribute :shop_paused do |object|
    object.paused?
  end

  attribute :group do |object|
    group = object.group
    next nil unless group

    {
      id: group.id,
      slug: group.slug,
      name: group.name,
      published_shops_count: group.published_shops_count
    }
  end

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_representation_url(object.image.variant(resize_to_limit: [ 1200, 1200 ], format: :webp, saver: { quality: 85 }), only_path: false)
    end
  end

  attribute :catalog_groups do |object|
    groups = object.catalog_groups.active_only.in_active_category.order(priority: :asc, created_at: :asc)
    CatalogGroupSerializer.new(groups).serializable_hash[:data]
  end

  attribute :catalog_categories do |object|
    categories = object.catalog_categories.active_only.order(priority: :desc, created_at: :asc)
    CatalogCategorySerializer.new(categories, params: { admin: false, with_groups: false }).serializable_hash[:data]
  end

  attribute :shop_delivery_config do |object|
    ShopDeliveryConfigSerializer.new(object.shop_delivery_config)
  end

  attribute :shop_payment_config do |object|
    ShopPaymentConfigPublicSerializer.new(object.shop_payment_config)
  end

  attribute :shop_schedule_config do |object|
    ShopScheduleConfigSerializer.new(object.shop_schedule_config)
  end

  attribute :shop_hours do |object|
    active_schedule = object.shop_working_schedules.includes(:days).find_by(active: true)
    active_schedule = nil unless active_schedule&.days&.any?(&:active?)

    if active_schedule
      day_names = %w[sunday monday tuesday wednesday thursday friday saturday]
      day_names.each_with_index.each_with_object({}) do |(day, index), result|
        schedule_day = active_schedule.days.find { |entry| entry.day_of_week == index }
        result["#{day}_active"] = schedule_day&.active? || false
        result["#{day}_open"] = schedule_day&.open&.strftime("%H:%M")
        result["#{day}_close"] = schedule_day&.close&.strftime("%H:%M")
        result["#{day}_second_open"] = schedule_day&.second_open&.strftime("%H:%M")
        result["#{day}_second_close"] = schedule_day&.second_close&.strftime("%H:%M")
      end
    elsif object.shop_schedule_config
      ShopScheduleConfigSerializer.new(object.shop_schedule_config).serializable_hash[:data][:attributes]
    end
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
