module DeliveryFees
  module Interactors
    # Calcula a taxa de entrega a partir da distância viária entre a loja e o
    # endereço confirmado pelo cliente. É a fonte única do cálculo por KM:
    # tanto a prévia do checkout quanto a criação do pedido passam por aqui.
    class CalculateByKm
      include Interactor
      include SentryCapturable

      delegate :shop_delivery_config, :destination, to: :context

      def call
        context.fail!(error: "Loja não utiliza taxa por quilometragem") unless shop_delivery_config&.delivery_fee_by_km?
        context.fail!(error: "Loja ainda não configurou a localização para entrega por quilometragem") if origin.blank?
        context.fail!(error: "Localização de entrega não informada") if destination.blank?

        route = calculate_route

        context.distance_km = route.distance_km
        context.duration_minutes = route.duration_minutes

        unless shop_delivery_config.within_delivery_range?(route.distance_km)
          context.fail!(error: out_of_range_message(route.distance_km))
        end

        tier = shop_delivery_config.distance_tier_for(route.distance_km)
        context.fail!(error: out_of_range_message(route.distance_km)) if tier.nil?

        context.tier = tier
        resolve_amount(tier.amount, route.distance_km)
      end

      private

      def calculate_route
        Geo::Provider.current.route(origin: origin, destination: destination)
      rescue Geo::Providers::Error => e
        context.fail!(error: e.message)
      end

      def origin
        @origin ||= shop_delivery_config&.coordinates
      end

      def resolve_amount(tier_amount, distance_km)
        item_eval = DeliveryFees::ItemFreeDeliveryEvaluator.call(
          catalog_items: context.catalog_items,
          shop_delivery_config: shop_delivery_config,
          distance_km: distance_km
        )

        if item_eval.qualified?
          context.amount = 0
          context.free_delivery_reason = "item"
          context.free_delivery_item_name = item_eval.qualifying_item.name
          return
        end

        threshold = shop_delivery_config.min_value_free_delivery
        if threshold.present? && threshold.to_f > 0 && context.items_total.present? && context.items_total.to_f >= threshold.to_f
          context.amount = 0
          context.free_delivery_reason = "threshold"
          context.free_delivery_item_name = nil
          return
        end

        context.amount = tier_amount
        context.free_delivery_reason = nil
        context.free_delivery_item_name = nil
      end

      def out_of_range_message(distance_km)
        "Endereço fora da área de entrega desta loja (#{format('%.1f', distance_km).tr('.', ',')} km)"
      end
    end
  end
end
