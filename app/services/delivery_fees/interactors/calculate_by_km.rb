module DeliveryFees
  module Interactors
    # Calcula a taxa de entrega a partir da distância viária entre a loja e o
    # endereço confirmado pelo cliente. É a fonte única do cálculo por KM:
    # tanto a prévia do checkout quanto a criação do pedido passam por aqui.
    # Sem rota (provedor fora do ar), estima pela linha reta para não travar o pedido.
    class CalculateByKm
      include Interactor
      include SentryCapturable

      ESTIMATE_FACTOR = 1.3
      # Limite da coluna order_addresses.distance_km
      MAX_DISTANCE_KM = 9_999

      delegate :shop_delivery_config, :destination, to: :context

      def call
        context.fail!(error: "Loja não utiliza taxa por quilometragem") unless shop_delivery_config&.delivery_fee_by_km?
        context.fail!(error: "Loja ainda não configurou a localização para entrega por quilometragem") if origin.blank?
        context.fail!(error: "Localização de entrega não informada") if destination.blank?

        route = calculate_route

        context.distance_km = route.distance_km
        context.duration_minutes = route.duration_minutes

        if route.distance_km > MAX_DISTANCE_KM || !shop_delivery_config.within_delivery_range?(route.distance_km)
          context.fail!(error: out_of_range_message(route.distance_km))
        end

        tier = shop_delivery_config.distance_tier_for(route.distance_km)
        context.fail!(error: out_of_range_message(route.distance_km)) if tier.nil?

        context.tier = tier
        context.free_delivery_minimum = shop_delivery_config.free_delivery_minimum_for(tier)
        resolve_amount(tier.amount, route.distance_km)
      end

      private

      def calculate_route
        context.estimated = false
        Geo::Provider.current.route(origin: origin, destination: destination)
      rescue Geo::Providers::Error => e
        Rails.logger.warn("[CalculateByKm] rota indisponível, usando linha reta: #{e.message}")
        context.estimated = true
        # Fica fora do cache do provedor: a próxima consulta tenta a rota de novo
        Geo::Route.new(distance_km: (Geo::Coordinates.straight_line_km(origin, destination) * ESTIMATE_FACTOR).round(2))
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

        minimum = context.free_delivery_minimum
        if minimum && context.items_total.present? && context.items_total.to_d.round(2) >= minimum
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
