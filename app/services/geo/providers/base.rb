module Geo
  module Providers
    class Base
      AUTOCOMPLETE_TTL = 24.hours
      REVERSE_TTL = 24.hours
      ROUTE_TTL = 7.days

      # Precisão de ~11m ao arredondar coordenadas para 4 casas. Suficiente para
      # reaproveitar rotas entre clientes do mesmo quarteirão sem alterar a faixa.
      COORDINATE_CACHE_PRECISION = 4

      private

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
