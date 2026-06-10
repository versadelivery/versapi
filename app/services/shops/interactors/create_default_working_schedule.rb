module Shops
  module Interactors
    class CreateDefaultWorkingSchedule
      include Interactor

      delegate :shop, to: :context

      def call
        create_working_schedule
      end

      private

      def create_working_schedule
        shop.shop_working_schedules.create!(
          name: "Horário Principal",
          active: true,
          days_attributes: (0..6).map { |day| { day_of_week: day, active: false } }
        )
      end
    end
  end
end
