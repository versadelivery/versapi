module ShopDeliveryConfigs
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        context.shop_delivery_config = update_shop_delivery_config
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e, message: e.record.errors.full_messages.to_sentence)
      end

      private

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
