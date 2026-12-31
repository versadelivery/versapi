# Proxy dos serviços de geocoding. Mantém a chave do provider no backend e
# limita as buscas ao contexto de uma loja/grupo existente.
class GeocodingController < ActionController::API
  MIN_QUERY_LENGTH = 3
  MAX_QUERY_LENGTH = 120
  # Lojas acima de 120 km entre si formam clusters separados para nunca tirar a média no meio de outro estado
  GROUP_CLUSTER_MAX_KM = 120.0
  MAX_GROUP_CLUSTERS = 3
  MAX_RESULTS = 6

  # O cadastro de loja usa a busca antes de a loja existir (sem shop_id/group_slug): o limite por IP evita que esse
  # caminho aberto vire um proxy gratuito da chave do provedor. Quem já tem loja ou grupo (configuração de entrega,
  # escolha de filial, checkout do cliente) não é limitado.
  rate_limit to: 120, within: 1.minute, by: -> { request.remote_ip },
             unless: -> { params[:shop_id].present? || params[:group_slug].present? },
             with: -> { render json: { error: "Muitas buscas seguidas, aguarde um instante" }, status: :too_many_requests }

  before_action :set_shop

  def autocomplete
    query = params[:q].to_s.strip

    return render json: { data: [] } if query.length < MIN_QUERY_LENGTH

    truncated = query.first(MAX_QUERY_LENGTH)
    places = search_places_for_context(truncated)
    render json: { data: places.map(&:to_h) }
  rescue Geo::Providers::Error => e
    render json: { error: e.message }, status: :service_unavailable
  end

  def reverse
    latitude = params[:latitude] || params[:lat]
    longitude = params[:longitude] || params[:lon]

    return render json: { error: "Coordenadas obrigatórias" }, status: :bad_request if latitude.blank? || longitude.blank?

    coordinates = Geo::Coordinates.parse(latitude, longitude)
    return render json: { error: "Localização inválida" }, status: :unprocessable_entity if coordinates.nil?

    place = Geo::Provider.current.reverse(latitude: coordinates.first, longitude: coordinates.last)
    render json: { data: place&.to_h }
  rescue Geo::Providers::Error => e
    render json: { error: e.message }, status: :service_unavailable
  end

  private

  # shop_id ou group_slug são opcionais; quando vêm, precisam existir
  def set_shop
    if params[:shop_id].present?
      @shop = Shop.find_by(id: params[:shop_id]) || Shop.find_by(slug: params[:shop_id])
      render json: { error: "Loja não encontrada" }, status: :not_found if @shop.nil?
    elsif params[:group_slug].present?
      @group = begin
        ShopGroup.friendly.find(params[:group_slug])
      rescue ActiveRecord::RecordNotFound
        nil
      end
      return render json: { error: "Grupo não encontrado" }, status: :not_found if @group.nil?

      @group_shops = @group.published_shops.includes(:shop_delivery_config).ordered.to_a
      @shop = @group_shops.find { |s| s.shop_delivery_config&.coordinates.present? } ||
              @group_shops.first ||
              @group.primary_shop
    end
  end

  # Prioriza resultados próximos da loja (ou de cada região atendida pelas lojas do grupo):
  # em cidades pequenas isso evita que ruas homônimas de outros municípios apareçam primeiro.
  def search_places_for_context(text)
    provider = Geo::Provider.current

    if @group.present?
      clusters = group_region_biases
      if clusters.size > 1
        buckets = clusters.first(MAX_GROUP_CLUSTERS).map do |cluster_bias|
          Array(provider.autocomplete(text: text, bias: cluster_bias))
        end
        seen = {}
        merged = []
        max_len = buckets.map(&:size).max.to_i
        max_len.times do |idx|
          buckets.each do |bucket|
            place = bucket[idx]
            next unless place

            key = "#{place.label.to_s.downcase}|#{place.latitude.to_f.round(4)}|#{place.longitude.to_f.round(4)}"
            next if seen[key]

            seen[key] = true
            merged << place
            return merged if merged.size >= MAX_RESULTS
          end
        end
        return merged
      end

      return provider.autocomplete(text: text, bias: clusters.first)
    end

    provider.autocomplete(text: text, bias: bias)
  end

  def group_region_biases
    coords = Array(@group_shops).filter_map do |s|
      s.shop_delivery_config&.coordinates ||
        ([ s.latitude.to_f, s.longitude.to_f ] if s.latitude.present? && s.longitude.present?) ||
        Shops::Geocoder.fill_coordinates(s)
    end
    return [] if coords.empty?

    clusters = []
    coords.each do |point|
      cluster = clusters.find { |group| Geo::Coordinates.straight_line_km(group.first, point) <= GROUP_CLUSTER_MAX_KM }
      if cluster
        cluster << point
      else
        clusters << [ point ]
      end
    end

    clusters.map do |points|
      [
        (points.sum(&:first) / points.size).round(6),
        (points.sum(&:last) / points.size).round(6)
      ]
    end
  end

  def bias
    @shop&.shop_delivery_config&.coordinates ||
      ([ @shop.latitude.to_f, @shop.longitude.to_f ] if @shop&.latitude.present? && @shop&.longitude.present?)
  end
end
