module ShopDeliveryConfigs
  module Interactors
    # Substitui as faixas de quilometragem da loja em bloco. As faixas são
    # contíguas e semiabertas — [min_km, max_km) — de forma que uma distância
    # exatamente igual ao limite pertença sempre à faixa seguinte.
    class ReplaceDistanceTiers
      include Interactor
      include SentryCapturable

      delegate :distance_tiers, :shop_delivery_config, to: :context

      def call
        if distance_tiers.nil?
          if shop_delivery_config.delivery_fee_by_km? && shop_delivery_config.shop_delivery_distance_tiers.empty?
            context.fail!(error: "Cadastre ao menos uma faixa de quilometragem")
          end

          return
        end

        tiers = normalize(distance_tiers)
        validate_sequence!(tiers)

        ActiveRecord::Base.transaction do
          shop_delivery_config.shop_delivery_distance_tiers.destroy_all
          tiers.each { |tier| shop_delivery_config.shop_delivery_distance_tiers.create!(tier) }
        end

        shop_delivery_config.shop_delivery_distance_tiers.reload
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def normalize(tiers)
        tiers.map do |tier|
          attributes = tier.respond_to?(:to_h) ? tier.to_h.symbolize_keys : tier

          {
            min_km: decimal(attributes[:min_km]) || 0.to_d,
            max_km: decimal(attributes[:max_km]),
            amount: decimal(attributes[:amount]) || 0.to_d
          }
        end.sort_by { |tier| tier[:min_km] }
      end

      def decimal(value)
        value.to_s.presence&.to_d
      rescue ArgumentError
        nil
      end

      def validate_sequence!(tiers)
        context.fail!(error: "Cadastre ao menos uma faixa de quilometragem") if tiers.empty?
        context.fail!(error: "A primeira faixa deve começar em 0 km") unless tiers.first[:min_km].zero?

        tiers.each_with_index do |tier, index|
          is_last = index == tiers.size - 1

          if tier[:max_km].nil? && !is_last
            context.fail!(error: "Apenas a última faixa pode ficar sem distância final")
          end

          if tier[:max_km].present? && tier[:max_km] <= tier[:min_km]
            context.fail!(error: "A distância final de cada faixa deve ser maior que a inicial")
          end

          context.fail!(error: "Os valores das faixas não podem ser negativos") if tier[:amount].negative?

          next if is_last

          if tiers[index + 1][:min_km] != tier[:max_km]
            context.fail!(error: "As faixas precisam ser contínuas, sem sobreposição nem intervalos vazios")
          end
        end
      end
    end
  end
end
