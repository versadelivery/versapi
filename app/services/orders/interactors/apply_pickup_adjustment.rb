module Orders
  module Interactors
    class ApplyPickupAdjustment
      include Interactor

      delegate :order, :shop, to: :context

      def call
        order.update!(pickup_adjustment_amount: amount)
      end

      private

      def amount
        return 0 unless order.withdrawal?
        config = shop.shop_delivery_config
        return 0 unless config && !config.pickup_adjustment_none?
        value = config.pickup_adjustment_value.to_f
        value = order.total_items_price.to_f * value / 100.0 if config.pickup_value_percentage?
        config.pickup_adjustment_discount? ? -value : value
      end
    end
  end
end
