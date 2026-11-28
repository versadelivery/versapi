module Reports
  module Interactors
    class CalculateAverageDeliveryTime
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        orders = shop.orders
                     .where(created_at: parsed_start.beginning_of_day..parsed_end.end_of_day)
                     .where.not(left_for_delivery_at: nil)
                     .where.not(delivered_at: nil)
                     .where.not(status: :cancelled)

        context.data = build_daily_breakdown(orders, parsed_start, parsed_end)
        context.summary = build_summary(orders, context.data)
      rescue ArgumentError => e
        capture_and_fail!(e, message: "Formato de data inválido: #{e.message}")
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_params!
        context.fail!(error: "Shop é obrigatório") if shop.nil?
        context.fail!(error: "Data de início é obrigatória") if start_date.blank?
        context.fail!(error: "Data de fim é obrigatória") if end_date.blank?
      end

      def build_daily_breakdown(orders, range_start, range_end)
        grouped = orders.group_by { |o| o.created_at.to_date }

        (range_start..range_end).map do |date|
          day_orders = grouped[date] || []

          if day_orders.any?
            minutes = day_orders.map { |o| (o.delivered_at - o.left_for_delivery_at) / 60.0 }
            avg = (minutes.sum / minutes.size).round(1)
          else
            avg = 0.0
          end

          {
            date: date.to_s,
            label: date.strftime("%d/%m"),
            average_minutes: avg,
            order_count: day_orders.size
          }
        end
      end

      def build_summary(orders, daily_data)
        total = orders.count

        if total > 0
          all_minutes = orders.map { |o| (o.delivered_at - o.left_for_delivery_at) / 60.0 }
          overall_avg = (all_minutes.sum / all_minutes.size).round(1)
        else
          overall_avg = 0.0
        end

        days_with_data = daily_data.select { |d| d[:order_count] > 0 }

        best = days_with_data.min_by { |d| d[:average_minutes] }
        worst = days_with_data.max_by { |d| d[:average_minutes] }

        {
          total_orders: total,
          overall_average_minutes: overall_avg,
          best_day: best ? { date: best[:date], label: best[:label], average_minutes: best[:average_minutes] } : nil,
          worst_day: worst ? { date: worst[:date], label: worst[:label], average_minutes: worst[:average_minutes] } : nil
        }
      end
    end
  end
end
