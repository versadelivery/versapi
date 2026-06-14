module ShopScheduleConfigs
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        context.shop_schedule_config = update_shop_schedule_config
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def update_shop_schedule_config
        shop_schedule_config.update!(params)
        shop_schedule_config
      end

      def shop_schedule_config
        @shop_schedule_config ||= shop.shop_schedule_config
      end
    end
  end
end
