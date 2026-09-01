module Orders
  module Interactors
    class CalculateDeliveryFee
      include Interactor
      include SentryCapturable

      delegate :order, :address, :shop, to: :context

      def call
        update_order_delivery_fee
      end

      private

      def update_order_delivery_fee
        order.update(delivery_fee: calculate_delivery_fee)
      end

      def calculate_delivery_fee
        return 0 if order.withdrawal
        case shop_delivery_kind
        when "fixed"
          shop_delivery_config.amount
        when "per_neighborhood"
          calculate_per_neighborhood_delivery_fee
        when "per_km"
          calculate_per_km_delivery_fee
        else
          nil
        end
      end

      def calculate_per_km_delivery_fee
        result = DeliveryFee::Calculators::ByDistance.call(
          shop_delivery_config: shop_delivery_config,
          origin: { latitude: shop.latitude, longitude: shop.longitude },
          destination: { latitude: address.latitude, longitude: address.longitude },
          order_total: order.total_items_price
        )

        address.update(distance_km: result[:distance_km])

        unless result[:deliverable]
          return context.fail!(error: "Endereço fora da área de entrega (máx. #{shop_delivery_config.max_delivery_distance_km.to_i} km)")
        end

        result[:fee]
      end

      def calculate_per_neighborhood_delivery_fee
        return calculate_min_value_free_delivery if shop_delivery_neighborhood.min_value_free_delivery.present?
        shop_delivery_neighborhood.amount
      end

      def calculate_min_value_free_delivery
        return 0 if order.total_items_price >= shop_delivery_neighborhood.min_value_free_delivery
        shop_delivery_neighborhood.amount
      end

      def shop_delivery_neighborhood
        @shop_delivery_neighborhood ||= address.shop_delivery_neighborhood
      end

      def shop_delivery_config
        @shop_delivery_config ||= shop.shop_delivery_config
      end

      def shop_delivery_kind
        @shop_delivery_kind ||= shop_delivery_config.delivery_fee_kind
      end
    end
  end
end
