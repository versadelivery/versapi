class ReducedShopSerializer < ApplicationSerializer
  attributes :id, :group_id, :status, :display_order, :cellphone, :name, :slug, :address, :address_street, :address_number, :address_complement, :address_neighborhood, :address_city, :address_state, :description, :approved, :whatsapp_order_confirmation_template, :auto_accept_orders, :auto_open_cash_register,
             :welcome_message, :banner_text, :banner_active, :header_color, :background_color, :group_color, :catalog_layout, :accent_color, :status_text_color,
             :estimated_prep_time, :estimated_delivery_time, :business_category,
             :barcode_not_found_action, :scale_label_mode,
             :scheduling_mode, :scheduling_min_lead_minutes, :scheduling_max_days, :scheduling_slot_minutes

  # Dado interno da loja: fica de fora quando quem lê o pedido é o cliente (params[:public])
  PRIVATE = proc { |_record, params| !params[:public] }

  attribute :email, if: PRIVATE
  attribute :default_delivery_person_id, if: PRIVATE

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

  attribute :admin_banner_url do |object|
    if object.admin_banner.attached?
      Rails.application.routes.url_helpers.rails_representation_url(object.admin_banner.variant(resize_to_limit: [ 1920, 1080 ], format: :webp, saver: { quality: 82 }), only_path: false)
    end
  end

  attribute :order_flow do |object|
    config = object.shop_order_flow_config
    config&.statuses || ShopOrderFlowConfig::AVAILABLE_STATUSES
  end

  attribute :document, if: PRIVATE do |object|
    object.effective_billing_config&.document
  end

  attribute :default_delivery_person_name, if: PRIVATE do |object|
    object.default_delivery_person&.name
  end

  attribute :auto_open_cash_register_time do |object|
    object.auto_open_cash_register_time&.strftime("%H:%M")
  end

  attribute :shop_status do |object|
    object.shop_status
  end

  attribute :billing_status, if: PRIVATE do |object|
    charges_scope = object.group ? object.group.monthly_charges : object.monthly_charges
    charge = charges_scope.order(reference_year: :desc, reference_month: :desc).first
    revenue = charge&.monthly_revenue.to_f || 0
    tier = MonthlyCharge.calculate_tier_and_amount(revenue)
    details = MonthlyCharge.tier_details(tier[:tier])

    {
      tier: tier[:tier].to_s,
      name: details[:name],
      amount: tier[:amount],
      color: details[:color],
      monthly_revenue: revenue
    }
  end

  attribute :billing_tiers, if: PRIVATE do
    BillingTier.configuration.map do |tier|
      tier.merge(min_revenue: tier[:min_revenue].to_f, max_revenue: tier[:max_revenue]&.to_f, amount: tier[:amount].to_f)
    end
  end

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_representation_url(object.image.variant(resize_to_limit: [ 1200, 1200 ], format: :webp, saver: { quality: 85 }), only_path: false)
    end
  end
end
