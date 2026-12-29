module Geo
  # Resolve o adapter de geocoding/roteamento configurado.
  #
  # Geoapify é o provider padrão em produção: cobre autocomplete, reverse geocoding
  # e rota viária com uma única chave, permite uso comercial no plano gratuito e
  # exige atribuição. O adapter OSM (Photon + Nominatim + OSRM) não precisa de chave
  # e existe para desenvolvimento e como alternativa caso o provider seja trocado.
  module Provider
    module_function

    def current
      build
    end

    def build
      case ENV["GEO_PROVIDER"].presence || default_provider
      when "osm"
        Geo::Providers::Osm.new
      else
        Geo::Providers::Geoapify.new
      end
    end

    def default_provider
      ENV["GEOAPIFY_API_KEY"].present? ? "geoapify" : "osm"
    end
  end
end
