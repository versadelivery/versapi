module ShopPaymentConfigs
  module Interactors
    class Update
      include Interactor

      delegate :params, :shop, to: :context

      def call
        context.shop_payment_config = update_shop_payment_config
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def update_shop_payment_config
        shop_payment_config.update!(params)
        shop_payment_config.reload
      end

      def shop_payment_config
        @shop_payment_config ||= shop.shop_payment_config
      end
    end
  end
end
