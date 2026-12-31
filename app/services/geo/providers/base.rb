module Geo
  module Providers
    class Base
      AUTOCOMPLETE_TTL = 24.hours
      REVERSE_TTL = 24.hours
      ROUTE_TTL = 7.days

      # Precisão de ~11m ao arredondar coordenadas para 4 casas. Suficiente para
      # reaproveitar rotas entre clientes do mesmo quarteirão sem alterar a faixa.
      COORDINATE_CACHE_PRECISION = 4

      # Retângulo geográfico aproximado do Brasil [min_lon, min_lat, max_lon, max_lat]
      BRAZIL_BBOX = [ -73.99, -33.75, -34.79, 5.27 ].freeze
      DEFAULT_LOCAL_RADIUS_KM = 40.0

      private

      def region_bbox_for(bias, radius_km: DEFAULT_LOCAL_RADIUS_KM)
        return nil if bias.blank?

        lat = bias[0].to_f
        lon = bias[1].to_f
        lat_delta = radius_km / 111.0
        cos_lat = [ Math.cos(lat * Math::PI / 180.0).abs, 0.2 ].max
        lon_delta = radius_km / (111.0 * cos_lat)

        [
          [ lon - lon_delta, BRAZIL_BBOX[0] ].max.round(4),
          [ lat - lat_delta, BRAZIL_BBOX[1] ].max.round(4),
          [ lon + lon_delta, BRAZIL_BBOX[2] ].min.round(4),
          [ lat + lat_delta, BRAZIL_BBOX[3] ].min.round(4)
        ]
      end

      # O bairro é deliberadamente deixado de fora do rótulo. Em cidades pequenas
      # o OpenStreetMap mapeia pouquíssimos bairros — Itapajé/CE tem dois para a
      # cidade inteira — e o geocoder acaba atribuindo o mesmo a endereços que não
      # pertencem a ele. Cidade e estado já bastam para distinguir ruas homônimas.
      def compose_label(parts)
        parts.compact_blank.uniq.join(", ")
      end

      def cache(key, expires_in:)
        Rails.cache.fetch(key, expires_in: expires_in) { yield }
      end

      def coordinate_key(coordinates)
        coordinates.map { |value| value.to_f.round(COORDINATE_CACHE_PRECISION) }.join(",")
      end

      def connection(url)
        Faraday.new(url: url) do |conn|
          conn.options.timeout = 8
          conn.options.open_timeout = 4
          conn.headers["User-Agent"] = user_agent
          conn.response :json, parser_options: { symbolize_names: true }
          conn.adapter Faraday.default_adapter
        end
      end

      def user_agent
        ENV.fetch("GEO_USER_AGENT", "VersaDelivery/1.0 (+https://versadelivery.com.br)")
      end

      def get!(client, path, params)
        response = client.get(path, params)
        raise Error, "Geo provider respondeu #{response.status}" unless response.success?

        # Página de erro com status 200 chega como texto
        raise Error, "Geo provider respondeu em formato inesperado" unless response.body.is_a?(Hash)

        response.body
      rescue Faraday::Error => e
        raise Error, "Falha ao contatar o serviço de localização: #{e.message}"
      end
    end
  end
end
