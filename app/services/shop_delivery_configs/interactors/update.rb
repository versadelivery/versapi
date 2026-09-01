module ShopDeliveryConfigs
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      GEOCODE_ERROR = "Não foi possível localizar o endereço da sua loja. Verifique o endereço em Configurações > Geral.".freeze

      def call
        ActiveRecord::Base.transaction do
          context.fail!(error: GEOCODE_ERROR) if switching_to_per_km? && !geocode_shop!
          context.shop_delivery_config = update_shop_delivery_config
        end
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def switching_to_per_km?
        params[:delivery_fee_kind].to_s == "per_km" && shop.latitude.blank?
      end

      def geocode_shop!
        return false if shop.address.blank?
        coords = Geocoding::Client.new.geocode(shop.address)
        return false unless coords
        shop.update!(latitude: coords[:latitude], longitude: coords[:longitude])
        true
      end

      def update_shop_delivery_config
        config = shop_delivery_config
        return context.fail!(error: "Configuração de entrega não encontrada") if config.nil?
        config.update!(params)
        config.reload
      end

      def shop_delivery_config
        @shop_delivery_config ||= shop.shop_delivery_config
      end
    end
  end
end
