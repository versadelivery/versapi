class Customers::GroupsController < CustomersController
  skip_before_action :authenticate_request!

  # GET /customers/groups/:group_slug
  def show
    group = find_group
    return unless group

    if group.suspended?
      return render json: { error: "Loja temporariamente indisponível.", code: "GROUP_SUSPENDED" }, status: :forbidden
    end

    shops = group.published_shops
                 .includes(:shop_delivery_config, :shop_working_schedules, :shop_schedule_config, image_attachment: :blob)
                 .ordered

    render json: {
      group: {
        id: group.id,
        slug: group.slug,
        name: group.name,
        status: group.status,
        billing_delinquent: group.billing_delinquent?
      },
      published_shops: shops.map { |shop| serialize_published_shop(shop) },
      single_shop: shops.size == 1
    }, status: :ok
  end

  # GET /customers/groups/:group_slug/shops/:shop_slug
  def shop
    group = find_group(not_found_code: "SHOP_NOT_FOUND")
    return unless group

    if group.suspended?
      return render json: { error: "Loja temporariamente indisponível.", code: "GROUP_SUSPENDED" }, status: :forbidden
    end

    shop = find_shop_in_group(group, params[:shop_slug])
    return render json: { error: "Loja não encontrada", code: "SHOP_NOT_FOUND" }, status: :not_found unless shop

    if shop.blocked?
      return render json: { error: "Esta loja está temporariamente indisponível", code: "SHOP_BLOCKED" }, status: :forbidden
    end

    if shop.draft? || shop.archived? || !shop.approved?
      return render json: { error: "Loja não encontrada", code: "SHOP_NOT_FOUND" }, status: :not_found
    end

    render json: ShopSerializer.new(shop), status: :ok
  end

  # POST /customers/groups/:group_slug/nearest_shops
  def nearest_shops
    group = find_group
    return unless group

    if group.suspended?
      return render json: { error: "Loja temporariamente indisponível.", code: "GROUP_SUSPENDED" }, status: :forbidden
    end

    destination = Geo::Coordinates.parse(params[:latitude], params[:longitude])
    if destination.nil?
      return render json: { error: "Coordenadas inválidas" }, status: :unprocessable_entity
    end

    shops = group.published_shops
                 .includes(shop_delivery_config: :shop_delivery_distance_tiers)
                 .includes(:shop_working_schedules, :shop_schedule_config)
                 .ordered

    evaluated = shops.each_with_index.map do |shop, index|
      evaluate_shop_distance(shop, destination, index)
    end

    sorted = evaluated.sort_by do |entry|
      [
        entry[:distance_km].nil? ? 1 : 0,
        entry[:distance_km] || Float::INFINITY,
        entry[:_order]
      ]
    end

    nearest_marked = false
    payload = sorted.map do |entry|
      is_nearest = false
      if !nearest_marked && entry[:distance_km].present?
        is_nearest = true
        nearest_marked = true
      end
      entry.except(:_order).merge(nearest: is_nearest)
    end

    render json: { shops: payload }, status: :ok
  end

  private

  def find_group(not_found_code: "GROUP_NOT_FOUND")
    ShopGroup.friendly.find(params[:group_slug])
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Loja não encontrada", code: not_found_code }, status: :not_found
    nil
  end

  def find_shop_in_group(group, shop_slug)
    group.shops.friendly.find(shop_slug)
  rescue ActiveRecord::RecordNotFound
    nil
  end

  def serialize_published_shop(shop)
    config = shop.shop_delivery_config
    coords = config&.coordinates || ([ shop.latitude, shop.longitude ] if shop.latitude.present? && shop.longitude.present?)

    image_url = if shop.image.attached?
      Rails.application.routes.url_helpers.rails_representation_url(
        shop.image.variant(resize_to_limit: [ 1200, 1200 ], format: :webp, saver: { quality: 85 }),
        only_path: false
      )
    end

    {
      id: shop.id,
      slug: shop.slug,
      name: shop.name,
      address: shop.address,
      cellphone: shop.cellphone,
      image_url: image_url,
      display_order: shop.display_order,
      is_open_now: !shop.is_closed?,
      status: shop.status,
      latitude: coords&.first&.to_f,
      longitude: coords&.last&.to_f,
      delivery_fee_kind: config&.delivery_fee_kind,
      accepts_delivery: config.nil? ? true : config.accepts_delivery?,
      accepts_pickup: config.nil? ? true : config.accepts_pickup?,
      estimated_delivery_time: shop.estimated_delivery_time
    }
  end

  def evaluate_shop_distance(shop, destination, order_index)
    config = shop.shop_delivery_config
    origin = config&.coordinates ||
             ([ shop.latitude.to_f, shop.longitude.to_f ] if shop.latitude.present? && shop.longitude.present?) ||
             Shops::Geocoder.fill_coordinates(shop)

    distance_km = nil
    duration_minutes = nil
    delivery_fee = nil
    out_of_range = false

    if origin.present?
      if config&.delivery_fee_by_km?
        result = DeliveryFees::Interactors::CalculateByKm.call(
          shop_delivery_config: config,
          destination: destination
        )
        distance_km = result.distance_km&.to_f
        duration_minutes = result.duration_minutes
        if result.success?
          delivery_fee = result.amount.to_f
        else
          out_of_range = true
        end
      else
        route = compute_route_for(origin, destination)
        distance_km = route.distance_km.to_f
        duration_minutes = route.duration_minutes
        delivery_fee = config&.fixed? ? config.amount&.to_f : nil
      end
    end

    {
      id: shop.id,
      slug: shop.slug,
      name: shop.name,
      address: shop.address,
      is_open_now: !shop.is_closed?,
      distance_km: distance_km,
      duration_minutes: duration_minutes,
      delivery_fee: delivery_fee,
      delivery_fee_kind: config&.delivery_fee_kind,
      out_of_range: out_of_range,
      _order: order_index
    }
  end

  def compute_route_for(origin, destination)
    Geo::Provider.current.route(origin: origin, destination: destination)
  rescue Geo::Providers::Error
    est_km = (Geo::Coordinates.straight_line_km(origin, destination) * DeliveryFees::Interactors::CalculateByKm::ESTIMATE_FACTOR).round(2)
    Geo::Route.new(distance_km: est_km)
  end
end
