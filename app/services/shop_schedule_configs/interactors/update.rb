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
        ActiveRecord::Base.transaction do
          shop_schedule_config.update!(params)
          sync_active_working_schedule
        end
        shop_schedule_config
      end

      def sync_active_working_schedule
        schedule = shop.shop_working_schedules.find_by(active: true)
        return unless schedule

        %w[sunday monday tuesday wednesday thursday friday saturday].each_with_index do |day, index|
          schedule.days.find_or_initialize_by(day_of_week: index).update!(
            active: shop_schedule_config.public_send("#{day}_active") || false,
            open: shop_schedule_config.public_send("#{day}_open"),
            close: shop_schedule_config.public_send("#{day}_close"),
            second_open: shop_schedule_config.public_send("#{day}_second_open"),
            second_close: shop_schedule_config.public_send("#{day}_second_close")
          )
        end
      end

      def shop_schedule_config
        @shop_schedule_config ||= shop.shop_schedule_config
      end
    end
  end
end
