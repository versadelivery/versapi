module Geo
  module Providers
    class Geoapify < Base
      BASE_URL = "https://api.geoapify.com".freeze
      COUNTRY_FILTER = "countrycode:br".freeze

      def initialize(api_key: nil)
        @api_key = api_key || ENV["GEOAPIFY_API_KEY"]
      end

      def autocomplete(text:, bias: nil)
        cache("geo/geoapify/autocomplete/v2/#{Digest::SHA256.hexdigest("#{text}|#{bias&.join(',')}")}", expires_in: AUTOCOMPLETE_TTL) do
          if bias.present?
            local_bbox = region_bbox_for(bias)
            local_places = fetch_geoapify_places(text: text, bias: bias, filter: "rect:#{local_bbox.join(',')}")
            next local_places if local_places.any?
          end

          fetch_geoapify_places(text: text, bias: bias, filter: COUNTRY_FILTER)
        end
      end

      def reverse(latitude:, longitude:)
        cache("geo/geoapify/reverse/#{coordinate_key([ latitude, longitude ])}", expires_in: REVERSE_TTL) do
          body = get!(connection(BASE_URL), "/v1/geocode/reverse", {
            lat: latitude,
            lon: longitude,
            lang: "pt",
            limit: 1,
            format: "json",
            apiKey: api_key!
          })

          result = Array(body[:results]).first
          result && build_place(result)
        end
      end

      def route(origin:, destination:)
        cache("geo/geoapify/route/#{coordinate_key(origin)}/#{coordinate_key(destination)}", expires_in: ROUTE_TTL) do
          body = get!(connection(BASE_URL), "/v1/routing", {
            waypoints: "#{origin[0]},#{origin[1]}|#{destination[0]},#{destination[1]}",
            mode: "drive",
            units: "metric",
            apiKey: api_key!
          })

          feature = body.dig(:features, 0)
          properties = feature&.dig(:properties)
          raise Error, "Não foi possível calcular a rota até este endereço" if properties.blank? || properties[:distance].nil?

          Geo::Route.new(
            distance_km: (properties[:distance].to_f / 1000).round(2),
            duration_minutes: (properties[:time].to_f / 60).round,
            geometry: extract_geometry(feature[:geometry])
          )
        end
      end

      private

      attr_reader :api_key

      def fetch_geoapify_places(text:, bias:, filter:)
        params = {
          text: text,
          filter: filter,
          lang: "pt",
          limit: 6,
          format: "json",
          apiKey: api_key!
        }
        params[:bias] = "proximity:#{bias[1]},#{bias[0]}" if bias.present?

        body = get!(connection(BASE_URL), "/v1/geocode/autocomplete", params)
        Array(body[:results])
          .select { |result| result[:country_code].blank? || result[:country_code].to_s.downcase == "br" }
          .map { |result| build_place(result) }
      end

      def api_key!
        raise Error, "GEOAPIFY_API_KEY não configurada" if api_key.blank?

        api_key
      end

      # O roteamento do Geoapify devolve MultiLineString (um trecho por perna do
      # trajeto); LineString aparece em rotas simples. GeoJSON usa [longitude,
      # latitude], e o mapa espera o inverso.
      def extract_geometry(geometry)
        return [] if geometry.blank?

        segments = geometry[:type] == "LineString" ? [ geometry[:coordinates] ] : geometry[:coordinates]
        Array(segments).flat_map { |segment| Array(segment).map { |lon, lat| [ lat, lon ] } }
      end

      def build_place(result)
        street = [ result[:street], result[:housenumber] ].compact_blank.join(", ").presence
        city = result[:city] || result[:town] || result[:village] || result[:municipality]

        Geo::Place.new(
          label: compose_label([ result[:name], street, city, result[:state] ]),
          street: street,
          road: result[:street],
          house_number: result[:housenumber],
          neighborhood: result[:suburb] || result[:district] || result[:quarter],
          city: city,
          state: result[:state],
          latitude: result[:lat].to_f,
          longitude: result[:lon].to_f
        )
      end
    end
  end
end
