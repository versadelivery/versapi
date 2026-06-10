module ShopDeliveryNeighborhoods
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        context.shop_delivery_neighborhood = create_shop_delivery_neighborhood
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def create_shop_delivery_neighborhood
        ShopDeliveryNeighborhood.create!(params.merge(shop_delivery_config: shop_delivery_config))
      end

      def shop_delivery_config
        @shop_delivery_config ||= shop.shop_delivery_config
      end
    end
  end
end
