module Shops
  module Interactors
    class SearchAddress
      include Interactor

      MIN_LENGTH = 5
      SUGGESTIONS_LIMIT = 5

      delegate :shop, :query, :city, :state, to: :context

      def call
        return context.fail!(error: "Loja não configurada para entrega por distância") unless per_km?

        if query.to_s.strip.length < MIN_LENGTH
          context.suggestions = []
          return
        end

        context.suggestions = Geocoding::Client.new.search(scoped_query, near: shop_coordinates, limit: SUGGESTIONS_LIMIT)
      end

      private

      # When the customer already told us their CEP, pin the search text to that city/state so
      # Nominatim only matches streets/neighborhoods there — otherwise a common street name could
      # resolve to a same-named street across the country instead of the customer's own city.
      def scoped_query
        return query if city.blank?
        [ query, [ city, state ].compact_blank.join(" - ") ].join(", ")
      end

      def per_km?
        shop.shop_delivery_config&.delivery_fee_by_distance?
      end

      def shop_coordinates
        return nil if shop.latitude.blank? || shop.longitude.blank?
        { latitude: shop.latitude, longitude: shop.longitude }
      end
    end
  end
end
