module Reports
  module Interactors
    class CalculateSalesByHour
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)

        total_orders = scope.count
        total_revenue = scope.sum(:total_price).to_f.round(2)

        quoted_tz = ActiveRecord::Base.connection.quote(Time.zone.tzinfo.identifier)

        hourly_data = scope
          .group(Arel.sql("EXTRACT(HOUR FROM #{Order::REPORT_AT_SQL} AT TIME ZONE 'UTC' AT TIME ZONE #{quoted_tz})"))
          .select(Arel.sql("EXTRACT(HOUR FROM #{Order::REPORT_AT_SQL} AT TIME ZONE 'UTC' AT TIME ZONE #{quoted_tz}) as hour, COUNT(*) as order_count, SUM(total_price) as revenue"))

        hourly_hash = hourly_data.each_with_object({}) do |row, hash|
          hash[row.hour.to_i] = { orders: row.order_count.to_i, revenue: row.revenue.to_f.round(2) }
        end

        context.data = (0..23).map do |hour|
          entry = hourly_hash[hour] || { orders: 0, revenue: 0.0 }
          {
            hour: hour,
            label: format("%02dh - %02dh", hour, (hour + 1) % 24),
            orders: entry[:orders],
            revenue: entry[:revenue],
            order_percentage: total_orders > 0 ? ((entry[:orders].to_f / total_orders) * 100).round(1) : 0.0,
            revenue_percentage: total_revenue > 0 ? ((entry[:revenue] / total_revenue) * 100).round(1) : 0.0
          }
        end

        context.summary = {
          total_orders: total_orders,
          total_revenue: total_revenue,
          peak_hour: find_peak_hour(context.data)
        }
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

      def base_scope(range_start, range_end)
        shop.orders
            .reported_between(range_start.beginning_of_day, range_end.end_of_day)
            .where.not(status: :cancelled)
      end

      def find_peak_hour(data)
        peak = data.max_by { |d| d[:orders] }
        return nil if peak.nil? || peak[:orders] == 0
        { label: peak[:label], orders: peak[:orders], revenue: peak[:revenue] }
      end
    end
  end
end
