module ShopWorkingSchedules
  module Interactors
    class Create
      include Interactor

      delegate :params, :shop, to: :context

      def call
        ActiveRecord::Base.transaction do
          shop.shop_working_schedules.update_all(active: false) if active?

          context.shop_working_schedule = shop.shop_working_schedules.create!(
            name: params[:name],
            active: active?,
            days_attributes: build_all_days
          )
        end
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      end

      private

      def active?
        ActiveModel::Type::Boolean.new.cast(params[:active])
      end

      def build_all_days
        (0..6).map do |day|
          { day_of_week: day, active: false }
        end
      end
    end
  end
end
