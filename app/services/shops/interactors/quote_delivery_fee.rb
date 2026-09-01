module Shops
  module Interactors
    class QuoteDeliveryFee
      include Interactor
      include SentryCapturable

      THROTTLE_WINDOW = 2.seconds
      MIN_ADDRESS_LENGTH = 8

      delegate :shop, :address_text, :order_total, :request_ip, :latitude, :longitude, to: :context

      def call
        context.fail!(error: "Loja não configurada para entrega por distância") unless per_km?
        context.fail!(error: "Informe o endereço") if address_text.blank? && confirmed_coords.blank?
        context.fail!(error: "Informe um endereço mais completo (rua e número).") if address_too_short?
        context.fail!(error: "Loja sem localização configurada") if shop.latitude.blank?
        context.fail!(error: "Muitas tentativas, aguarde um instante") if throttled?

        pin_confirmed = confirmed_coords
        coords = pin_confirmed || geocode
        context.fail!(error: "Não foi possível localizar esse endereço. Verifique e tente novamente.") unless coords

        result = DeliveryFee::Calculators::ByDistance.call(
          shop_delivery_config: shop.shop_delivery_config,
          origin: { latitude: shop.latitude, longitude: shop.longitude },
          destination: coords,
          order_total: order_total
        )

        context.delivery_fee = result[:fee]
        context.distance_km = result[:distance_km]
        context.deliverable = result[:deliverable]
        context.latitude = coords[:latitude]
        context.longitude = coords[:longitude]
        # Only reverse-geocode when the front sent raw coords (i.e. the customer dragged the pin) —
        # that's the one case where the address text on screen might not match the pin anymore.
        context.resolved_address = pin_confirmed ? reverse_geocode(pin_confirmed) : nil
      end

      private

      def per_km?
        shop.shop_delivery_config&.delivery_fee_by_distance?
      end

      # When the customer has already confirmed/adjusted the pin on the map, the front sends
      # the exact coordinates directly — skip re-geocoding the text (avoids drift between what
      # was shown on the map and what actually gets calculated).
      def confirmed_coords
        return nil if latitude.blank? || longitude.blank?
        { latitude: latitude.to_f, longitude: longitude.to_f }
      end

      def address_too_short?
        return false if confirmed_coords
        address_text.to_s.strip.length < MIN_ADDRESS_LENGTH
      end

      def geocode
        Geocoding::Client.new.geocode(address_text, near: { latitude: shop.latitude, longitude: shop.longitude })
      end

      def reverse_geocode(coords)
        Geocoding::Client.new.reverse_geocode(coords[:latitude], coords[:longitude])
      end

      def throttled?
        return false if request_ip.blank?
        key = "delivery_quote:throttle:#{shop.id}:#{request_ip}"
        return true if Rails.cache.exist?(key)
        Rails.cache.write(key, true, expires_in: THROTTLE_WINDOW)
        false
      end
    end
  end
end
