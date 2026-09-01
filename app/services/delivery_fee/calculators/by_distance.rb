module DeliveryFee
  module Calculators
    class ByDistance
      def self.call(...)
        new(...).call
      end

      def initialize(shop_delivery_config:, origin:, destination:, order_total:)
        @config = shop_delivery_config
        @origin = origin # { latitude:, longitude: }
        @destination = destination # { latitude:, longitude: }
        @order_total = order_total.to_f
      end

      def call
        distance_km = Geocoding::Haversine.distance_km(
          @origin[:latitude], @origin[:longitude],
          @destination[:latitude], @destination[:longitude]
        ).round(2)

        deliverable = @config.max_delivery_distance_km.blank? || distance_km <= @config.max_delivery_distance_km

        { distance_km: distance_km, fee: calculate_fee(distance_km), deliverable: deliverable }
      end

      private

      def calculate_fee(distance_km)
        return 0 if free_delivery?
        (@config.base_fee.to_f + distance_km * @config.price_per_km.to_f).round(2)
      end

      def free_delivery?
        @config.min_value_free_delivery.present? && @order_total >= @config.min_value_free_delivery.to_f
      end
    end
  end
end
