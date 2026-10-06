module Shops
  module Interactors
    class CreateDefaultDeliveryConfig
      include Interactor
      include SentryCapturable

      delegate :shop, :shop_location, to: :context

      def call
        create_delivery_config
      end

      private

      def create_delivery_config
        ShopDeliveryConfig.create!({ shop: shop, delivery_fee_kind: :to_be_agreed }.merge(location_attributes))
      rescue ActiveRecord::RecordInvalid
        context.fail!(error: "A localização escolhida no mapa é inválida", field: "shop_location")
      end

      # O pin escolhido no cadastro vira a localização da loja usada no cálculo por km.
      # Só vale com latitude e longitude juntas: meia localização é descartada.
      def location_attributes
        location = shop_location.to_h.symbolize_keys
        return {} if location[:latitude].blank? || location[:longitude].blank?

        { latitude: location[:latitude], longitude: location[:longitude], location_address: location[:address].presence }
      end
    end
  end
end
