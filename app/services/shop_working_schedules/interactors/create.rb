module ShopWorkingSchedules
  module Interactors
    class Create
      include Interactor

      delegate :params, :shop, to: :context

      def call
        context.shop_working_schedule = shop.shop_working_schedules.create!(
          name: params[:name],
          active: params.fetch(:active, false),
          days_attributes: build_all_days
        )
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def build_all_days
        (0..6).map do |day|
          { day_of_week: day, active: false }
        end
      end
    end
  end
end
