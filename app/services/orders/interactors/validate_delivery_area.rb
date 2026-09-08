module Orders
  module Interactors
    # Roda antes da criação do pedido para que um endereço fora da área de entrega
    # seja recusado sem deixar pedido órfão no painel da loja. O resultado da rota
    # é guardado no contexto e reaproveitado por CalculateDeliveryFee.
    class ValidateDeliveryArea
      include Interactor
      include SentryCapturable

      delegate :shop, :params, to: :context

      def call
        return unless delivery_by_km?
        return if withdrawal?

        # Tanto o checkout quanto o PDV confirmam a localização no mapa. Um pedido
        # lançado por um usuário da loja sem coordenadas ainda é aceito — é a saída
        # para atender quando o provedor de rotas está indisponível.
        if coordinates.blank?
          return if context.created_by_user_id.present?

          return context.fail!(error: "Confirme a localização da entrega no mapa")
        end

        result = DeliveryFees::Interactors::CalculateByKm.call(
          shop_delivery_config: shop_delivery_config,
          destination: coordinates
        )

        return context.fail!(error: result.error) unless result.success?

        context.km_delivery = {
          distance_km: result.distance_km,
          duration_minutes: result.duration_minutes,
          tier_amount: result.tier.amount
        }
      end

      private

      def delivery_by_km?
        shop_delivery_config&.delivery_fee_by_km?
      end

      def shop_delivery_config
        @shop_delivery_config ||= shop&.shop_delivery_config
      end

      def withdrawal?
        ActiveModel::Type::Boolean.new.cast(params[:withdrawal])
      end

      def coordinates
        address = params[:address]
        return nil if address.blank?
        return nil if address[:latitude].blank? || address[:longitude].blank?

        [ address[:latitude].to_f, address[:longitude].to_f ]
      end
    end
  end
end
