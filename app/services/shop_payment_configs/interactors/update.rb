module ShopPaymentConfigs
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        context.shop_payment_config = update_shop_payment_config
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def update_shop_payment_config
        config = shop_payment_config
        return context.fail!(error: "Configuração de pagamento não encontrada") if config.nil?
        config.update!(params)
        config.reload
      end

      def shop_payment_config
        @shop_payment_config ||= shop.shop_payment_config
      end
    end
  end
end
