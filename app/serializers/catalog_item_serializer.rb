class CatalogItemSerializer < ApplicationSerializer
  attributes :name, :print_name, :active, :description, :item_type, :price, :price_with_discount, :starting_price, :measure_interval, :min_weight, :max_weight, :priority,
             :prepare_methods_limit, :assembly_pricing_mode, :step_images_enabled,
             :assembly_print_label, :prepare_print_label, :extras_print_label,
             :highlight,
             :sunday_active, :monday_active, :tuesday_active, :wednesday_active, :thursday_active, :friday_active, :saturday_active,
             :promotion_tag, :best_seller_tag, :new_tag,
             :available_delivery, :available_dine_in, :available_catalog, :available_pdv, :shared_code,
             :free_delivery_enabled, :free_delivery_scope

  attributes :barcode, :scale_code, :cost, :ncm_code, if: ->(_object, params) { params && params[:admin] }

  attribute :free_delivery_max_distance_km do |object|
    object.free_delivery_max_distance_km&.to_f
  end

  attribute :free_delivery_neighborhood_ids do |object|
    object.free_delivery_neighborhoods.map(&:id)
  end

  attribute :image_url do |object|
    if object.image.attached?
      Rails.application.routes.url_helpers.rails_representation_url(object.image.variant(resize_to_limit: [ 1200, 1200 ], format: :webp, saver: { quality: 85 }), only_path: false)
    end
  end

  attribute :extra do |object|
    CatalogItemExtraSerializer.new(object.catalog_item_extras).serializable_hash
  end

  attribute :prepare_method do |object|
    CatalogItemPrepareMethodSerializer.new(object.catalog_item_prepare_methods).serializable_hash
  end

  attribute :steps do |object, params|
    CatalogItemStepSerializer.new(object.catalog_item_steps, params: (params || {}).merge(step_images: object.step_images_enabled && params&.dig(:step_photos) != false)).serializable_hash
  end

  attribute :shared_complements do |object|
    CatalogComplementGroupSerializer.new(object.catalog_complement_groups)
  end

  attribute :has_out_of_stock_ingredient do |object|
    object.ingredients.exists?(in_stock: false)
  end

  attribute :ingredients do |object|
    object.ingredients.map do |ingredient|
      {
        id: ingredient.id,
        name: ingredient.name,
        in_stock: ingredient.in_stock
      }
    end
  end
end
