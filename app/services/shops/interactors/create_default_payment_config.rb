module Shops
  module Interactors
    class CreateDefaultPaymentConfig
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        create_payment_config
      end

      private

      def create_payment_config
        ShopPaymentConfig.create!(shop: shop)
      end
    end
  end
end
