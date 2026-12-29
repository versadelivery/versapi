# Proxy dos serviços de geocoding. Mantém a chave do provider no backend e
# limita as buscas ao contexto de uma loja existente.
class GeocodingController < ActionController::API
  MIN_QUERY_LENGTH = 3
  MAX_QUERY_LENGTH = 120

  # O cadastro de loja usa a busca antes de a loja existir (sem shop_id): o limite por IP evita que esse
  # caminho aberto vire um proxy gratuito da chave do provedor. Quem já tem loja (configuração de entrega,
  # checkout do cliente) não é limitado, para um IP compartilhado atrás do proxy não derrubar a busca de todos.
  rate_limit to: 120, within: 1.minute, by: -> { request.remote_ip },
             unless: -> { params[:shop_id].present? },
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

  # shop_id é opcional (cadastro de loja nova); quando vem, precisa existir
  def set_shop
    return if params[:shop_id].blank?

    @shop = Shop.find_by(id: params[:shop_id]) || Shop.find_by(slug: params[:shop_id])

    render json: { error: "Loja não encontrada" }, status: :not_found if @shop.nil?
  end

  # Prioriza resultados próximos da loja: em cidades pequenas isso evita que ruas
  # homônimas de outros municípios apareçam antes das da própria cidade.
  def bias
    @shop&.shop_delivery_config&.coordinates
  end
end
