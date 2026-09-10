module ShopWorkingSchedules
  module Interactors
    class Update
      include Interactor

      delegate :params, :shop, :id, to: :context

      def call
        context.shop_working_schedule = update_schedule
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.message)
      rescue ActiveRecord::RecordNotFound
        context.fail!(error: "Horário não encontrado")
      end

      private

      def update_schedule
        schedule = shop.shop_working_schedules.find(id)

        if active?
          shop.shop_working_schedules.where.not(id: schedule.id).update_all(active: false)
        end

        schedule.update!(update_params)
        schedule
      end

      def update_params
        permitted = {}
        permitted[:name] = params[:name] if params.key?(:name)
        permitted[:active] = active? if params.key?(:active)
        permitted[:days_attributes] = build_days_attributes if params.key?(:days)
        permitted
      end

      def active?
        ActiveModel::Type::Boolean.new.cast(params[:active])
      end

      def build_days_attributes
        params[:days].map do |day|
          attr = { day_of_week: day[:day_of_week], active: day[:active] }
          attr[:open] = parse_time(day[:open]) if day.key?(:open)
          attr[:close] = parse_time(day[:close]) if day.key?(:close)
          attr[:id] = day[:id] if day.key?(:id)
          attr
        end
      end

      def parse_time(time_str)
        return nil if time_str.blank?
        Time.strptime(time_str, "%H:%M")
      rescue ArgumentError
        nil
      end
    end
  end
end
