# Proxy dos serviços de geocoding. Mantém a chave do provider no backend e
# limita as buscas ao contexto de uma loja existente.
class GeocodingController < ActionController::API
  MIN_QUERY_LENGTH = 3
  MAX_QUERY_LENGTH = 120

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

    place = Geo::Provider.current.reverse(latitude: latitude.to_f, longitude: longitude.to_f)
    render json: { data: place&.to_h }
  rescue Geo::Providers::Error => e
    render json: { error: e.message }, status: :service_unavailable
  end

  private

  def set_shop
    @shop = Shop.find_by(id: params[:shop_id]) || Shop.find_by(slug: params[:shop_id])

    render json: { error: "Loja não encontrada" }, status: :not_found if @shop.nil?
  end

  # Prioriza resultados próximos da loja: em cidades pequenas isso evita que ruas
  # homônimas de outros municípios apareçam antes das da própria cidade.
  def bias
    @shop.shop_delivery_config&.coordinates
  end
end
