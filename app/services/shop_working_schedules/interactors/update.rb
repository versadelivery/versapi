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
        sync_legacy_config(schedule) if schedule.active?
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
          attr[:second_open] = parse_time(day[:second_open]) if day.key?(:second_open)
          attr[:second_close] = parse_time(day[:second_close]) if day.key?(:second_close)
          attr[:id] = day[:id] if day.key?(:id)
          attr
        end
      end

      def parse_time(time_str)
        return nil if time_str.blank?

        Time.strptime(time_str.to_s, "%H:%M").strftime("%H:%M")
      rescue ArgumentError
        nil
      end

      def sync_legacy_config(schedule)
        config = shop.shop_schedule_config || shop.build_shop_schedule_config
        attributes = {}
        schedule.days.reload

        %w[sunday monday tuesday wednesday thursday friday saturday].each_with_index do |day, index|
          schedule_day = schedule.days.find { |entry| entry.day_of_week == index }
          attributes["#{day}_active"] = schedule_day&.active? || false
          attributes["#{day}_open"] = schedule_day&.open
          attributes["#{day}_close"] = schedule_day&.close
          attributes["#{day}_second_open"] = schedule_day&.second_open
          attributes["#{day}_second_close"] = schedule_day&.second_close
        end

        config.update!(attributes)
      end
    end
  end
end
