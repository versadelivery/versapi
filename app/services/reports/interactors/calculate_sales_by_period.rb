module Reports
  module Interactors
    class CalculateSalesByPeriod
      include Interactor
      include SentryCapturable

      # data do relatório (pago ou entregue) fica em UTC; bucket by São Paulo local time
      LOCAL_PAID_AT = "(#{Order::REPORT_AT_SQL} AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')".freeze

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)
        duration = (parsed_end - parsed_start).to_i + 1

        previous_end = parsed_start - 1.day
        previous_start = previous_end - duration + 1.day

        current = calculate_metrics(parsed_start, parsed_end)
        previous = calculate_metrics(previous_start, previous_end)
        daily = calculate_daily_breakdown(parsed_start, parsed_end)

        context.data = {
          current_period: {
            start_date: parsed_start.to_s,
            end_date: parsed_end.to_s,
            total_orders: current[:total_orders],
            gross_revenue: current[:gross_revenue],
            average_ticket: current[:average_ticket],
            daily_breakdown: daily
          },
          previous_period: {
            start_date: previous_start.to_s,
            end_date: previous_end.to_s,
            total_orders: previous[:total_orders],
            gross_revenue: previous[:gross_revenue],
            average_ticket: previous[:average_ticket]
          },
          comparison: {
            orders_variation: calculate_variation(previous[:total_orders], current[:total_orders]),
            revenue_variation: calculate_variation(previous[:gross_revenue], current[:gross_revenue]),
            ticket_variation: calculate_variation(previous[:average_ticket], current[:average_ticket])
          }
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

      def base_scope(range)
        shop.orders
            .reported_between(range.first.beginning_of_day, range.last.end_of_day)
            .where.not(status: :cancelled)
      end

      def calculate_metrics(range_start, range_end)
        scope = base_scope(range_start..range_end)
        total_orders = scope.count
        gross_revenue = scope.sum(:total_price).to_f.round(2)
        average_ticket = total_orders > 0 ? (gross_revenue / total_orders).round(2) : 0.0

        {
          total_orders: total_orders,
          gross_revenue: gross_revenue,
          average_ticket: average_ticket
        }
      end

      def calculate_daily_breakdown(range_start, range_end)
        scope = base_scope(range_start..range_end)

        daily_data = scope
          .group("DATE(#{LOCAL_PAID_AT})")
          .select("DATE(#{LOCAL_PAID_AT}) as day, COUNT(*) as orders_count, SUM(total_price) as revenue")

        daily_hash = daily_data.each_with_object({}) do |row, hash|
          hash[row.day.to_date] = { orders: row.orders_count, revenue: row.revenue.to_f.round(2) }
        end

        (range_start..range_end).map do |date|
          entry = daily_hash[date] || { orders: 0, revenue: 0.0 }
          {
            date: date.to_s,
            label: date.strftime("%d/%m"),
            orders: entry[:orders],
            revenue: entry[:revenue]
          }
        end
      end

      def calculate_variation(previous_value, current_value)
        return nil if previous_value.nil? || previous_value == 0
        ((current_value - previous_value).to_f / previous_value * 100).round(1)
      end
    end
  end
end
