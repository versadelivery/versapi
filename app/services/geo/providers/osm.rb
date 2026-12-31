module Geo
  module Providers
    # Adapter sem chave de API, montado sobre serviços públicos do ecossistema
    # OpenStreetMap: Photon para busca com autocomplete, Nominatim para reverse
    # geocoding e OSRM para rota viária.
    #
    # Os servidores públicos do Nominatim e do OSRM não garantem disponibilidade
    # para uso comercial, então este adapter é destinado a desenvolvimento e a
    # instalações que apontem para instâncias próprias via ENV.
    class Osm < Base
      PHOTON_URL = "https://photon.komoot.io".freeze
      NOMINATIM_URL = "https://nominatim.openstreetmap.org".freeze
      OSRM_URL = "https://router.project-osrm.org".freeze

      def autocomplete(text:, bias: nil)
        cache("geo/osm/autocomplete/v2/#{Digest::SHA256.hexdigest("#{text}|#{bias&.join(',')}")}", expires_in: AUTOCOMPLETE_TTL) do
          if bias.present?
            local_places = fetch_photon_places(text: text, bias: bias, bbox: region_bbox_for(bias))
            next local_places if local_places.any?
          end

          fetch_photon_places(text: text, bias: bias, bbox: BRAZIL_BBOX)
        end
      end

      def reverse(latitude:, longitude:)
        cache("geo/osm/reverse/#{coordinate_key([ latitude, longitude ])}", expires_in: REVERSE_TTL) do
          body = get!(connection(nominatim_url), "/reverse", {
            lat: latitude,
            lon: longitude,
            format: "jsonv2",
            "accept-language": "pt-BR",
            addressdetails: 1
          })

          next nil if body[:error].present?

          address = body[:address] || {}
          street = [ address[:road], address[:house_number] ].compact_blank.join(", ").presence
          city = address[:city] || address[:town] || address[:village] || address[:municipality]

          Geo::Place.new(
            label: compose_label([ body[:name], street, city, address[:state] ]),
            street: street,
            road: address[:road],
            house_number: address[:house_number],
            neighborhood: address[:suburb] || address[:neighbourhood] || address[:city_district],
            city: city,
            state: address[:state],
            latitude: body[:lat].to_f,
            longitude: body[:lon].to_f
          )
        end
      end

      def route(origin:, destination:)
        cache("geo/osm/route/#{coordinate_key(origin)}/#{coordinate_key(destination)}", expires_in: ROUTE_TTL) do
          path = "/route/v1/driving/#{origin[1]},#{origin[0]};#{destination[1]},#{destination[0]}"
          body = get!(connection(osrm_url), path, { overview: "simplified", geometries: "geojson" })

          route = Array(body[:routes]).first
          raise Error, "Não foi possível calcular a rota até este endereço" if route.blank? || route[:distance].nil?

          Geo::Route.new(
            distance_km: (route[:distance].to_f / 1000).round(2),
            duration_minutes: (route[:duration].to_f / 60).round,
            # GeoJSON vem como [longitude, latitude]; o mapa espera o inverso.
            geometry: Array(route.dig(:geometry, :coordinates)).map { |lon, lat| [ lat, lon ] }
          )
        end
      end

      private

      def fetch_photon_places(text:, bias:, bbox:)
        # O Photon aceita apenas default/de/en/fr. Os nomes de rua no OSM
        # brasileiro já vêm em português, então "default" preserva o original.
        params = { q: text, lang: "default", limit: 6 }
        if bias.present?
          params[:lat] = bias[0]
          params[:lon] = bias[1]
        end
        params[:bbox] = bbox.join(",") if bbox.present?

        body = get!(connection(photon_url), "/api", params)
        Array(body[:features])
          .select { |feature| brazilian_feature?(feature) }
          .map { |feature| build_place(feature) }
          .select { |place| place.latitude.present? }
      end

      def brazilian_feature?(feature)
        country_code = feature.dig(:properties, :countrycode).to_s.strip.upcase
        country_code.blank? || country_code == "BR"
      end

      def build_place(feature)
        properties = feature[:properties] || {}
        coordinates = feature.dig(:geometry, :coordinates) || []
        city = properties[:city] || properties[:town] || properties[:village]

        Geo::Place.new(
          label: compose_label([ properties[:name], properties[:street], city, properties[:state] ]),
          street: [ properties[:street] || properties[:name], properties[:housenumber] ].compact_blank.join(", ").presence,
          road: properties[:street] || properties[:name],
          house_number: properties[:housenumber],
          neighborhood: properties[:district] || properties[:suburb],
          city: city,
          state: properties[:state],
          latitude: coordinates[1],
          longitude: coordinates[0]
        )
      end

      def photon_url
        ENV.fetch("PHOTON_URL", PHOTON_URL)
      end

      def nominatim_url
        ENV.fetch("NOMINATIM_URL", NOMINATIM_URL)
      end

      def osrm_url
        ENV.fetch("OSRM_URL", OSRM_URL)
      end
    end
  end
end
