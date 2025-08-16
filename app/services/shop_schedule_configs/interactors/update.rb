module ShopScheduleConfigs
  module Interactors
    class Update
      include Interactor

      delegate :params, :shop, to: :context

      def call
        context.shop_schedule_config = update_shop_schedule_config
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def update_shop_schedule_config
        shop_schedule_config.update!(params)
        shop_schedule_config.reload
      end

      def shop_schedule_config
        @shop_schedule_config ||= shop.shop_schedule_config
      end
    end
  end
end