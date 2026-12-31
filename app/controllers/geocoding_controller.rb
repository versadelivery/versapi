# Proxy dos serviços de geocoding. Mantém a chave do provider no backend e
# limita as buscas ao contexto de uma loja/grupo existente.
class GeocodingController < ActionController::API
  MIN_QUERY_LENGTH = 3
  MAX_QUERY_LENGTH = 120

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

    places = Geo::Provider.current.autocomplete(text: query.first(MAX_QUERY_LENGTH), bias: bias)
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
      return render json: { error: "Loja não encontrada" }, status: :not_found if @shop.nil?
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

  # Prioriza resultados próximos da loja (ou do ponto médio entre as lojas publicadas do grupo):
  # em cidades pequenas isso evita que ruas homônimas de outros municípios apareçam primeiro.
  def bias
    if @group.present?
      coords = Array(@group_shops).filter_map do |s|
        s.shop_delivery_config&.coordinates ||
          ([ s.latitude.to_f, s.longitude.to_f ] if s.latitude.present? && s.longitude.present?) ||
          Shops::Geocoder.fill_coordinates(s)
      end
      if coords.any?
        avg_lat = (coords.sum(&:first) / coords.size).round(6)
        avg_lng = (coords.sum(&:last) / coords.size).round(6)
        return [ avg_lat, avg_lng ]
      end
    end

    @shop&.shop_delivery_config&.coordinates ||
      ([ @shop.latitude.to_f, @shop.longitude.to_f ] if @shop&.latitude.present? && @shop&.longitude.present?)
  end
end
