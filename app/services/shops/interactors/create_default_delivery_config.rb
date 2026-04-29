module Shops
  module Interactors
    class CreateDefaultDeliveryConfig
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        create_delivery_config
      end

      private

      def create_delivery_config
        ShopDeliveryConfig.create!(
          shop: shop,
          delivery_fee_kind: :to_be_agreed
        )
      end
    end
  end
end
