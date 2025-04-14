module ShopDeliveryConfigs
  module Interactors
    class Update
      include Interactor

      delegate :params, :shop, to: :context

      def call
        context.shop_delivery_config = update_shop_delivery_config
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def update_shop_delivery_config
        shop_delivery_config.update!(params)
        shop_delivery_config.reload!
      end

      def shop_delivery_config
        @shop_delivery_config ||= shop.shop_delivery_config
      end
    end
  end
end