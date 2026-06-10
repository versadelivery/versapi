module ShopDeliveryNeighborhoods
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :params, :shop_delivery_neighborhood, to: :context

      def call
        context.shop_delivery_neighborhood = update_shop_delivery_neighborhood
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def update_shop_delivery_neighborhood
        shop_delivery_neighborhood.update!(params)
        shop_delivery_neighborhood.reload
      end
    end
  end
end
