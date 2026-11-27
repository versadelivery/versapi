module Reports
  module Interactors
    class CalculateAverageTicket
      include Interactor
      include SentryCapturable

      # data do relatório (pago ou entregue) fica em UTC; bucket by São Paulo local time
      LOCAL_PAID_AT = "(#{Order::REPORT_AT_SQL} AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')".freeze

      delegate :shop, :start_date, :end_date, :granularity, to: :context

      VALID_GRANULARITIES = %w[daily weekly monthly].freeze

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)
        gran = (granularity.presence || "daily").to_s

        unless VALID_GRANULARITIES.include?(gran)
          context.fail!(error: "Granularidade inválida. Use: daily, weekly ou monthly")
        end

        scope = base_scope(parsed_start, parsed_end)

        total_orders = scope.count
        gross_revenue = scope.sum(:total_price).to_f.round(2)
        avg_ticket = total_orders > 0 ? (gross_revenue / total_orders).round(2) : 0.0

        context.summary = {
          total_orders: total_orders,
          gross_revenue: gross_revenue,
          average_ticket: avg_ticket
        }

        context.breakdown = send("breakdown_#{gran}", parsed_start, parsed_end)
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

      def breakdown_daily(range_start, range_end)
        scope = base_scope(range_start, range_end)

        daily_data = scope
          .group("DATE(#{LOCAL_PAID_AT})")
          .select("DATE(#{LOCAL_PAID_AT}) as day, COUNT(*) as orders_count, SUM(total_price) as revenue")

        daily_hash = daily_data.each_with_object({}) do |row, hash|
          hash[row.day.to_date] = { orders: row.orders_count, revenue: row.revenue.to_f.round(2) }
        end

        (range_start..range_end).map do |date|
          entry = daily_hash[date] || { orders: 0, revenue: 0.0 }
          avg = entry[:orders] > 0 ? (entry[:revenue] / entry[:orders]).round(2) : 0.0
          {
            period: date.to_s,
            label: date.strftime("%d/%m"),
            orders: entry[:orders],
            revenue: entry[:revenue],
            average_ticket: avg
          }
        end
      end

      def breakdown_weekly(range_start, range_end)
        scope = base_scope(range_start, range_end)

        weekly_data = scope
          .group("DATE_TRUNC('week', #{LOCAL_PAID_AT})")
          .select("DATE_TRUNC('week', #{LOCAL_PAID_AT}) as week_start, COUNT(*) as orders_count, SUM(total_price) as revenue")

        weekly_hash = weekly_data.each_with_object({}) do |row, hash|
          key = row.week_start.to_date
          hash[key] = { orders: row.orders_count, revenue: row.revenue.to_f.round(2) }
        end

        weeks = []
        current = range_start.beginning_of_week
        while current <= range_end
          week_end = [ current + 6.days, range_end ].min
          entry = weekly_hash[current] || { orders: 0, revenue: 0.0 }
          avg = entry[:orders] > 0 ? (entry[:revenue] / entry[:orders]).round(2) : 0.0
          weeks << {
            period: current.to_s,
            label: "#{current.strftime('%d/%m')} - #{week_end.strftime('%d/%m')}",
            orders: entry[:orders],
            revenue: entry[:revenue],
            average_ticket: avg
          }
          current += 7.days
        end

        weeks
      end

      def breakdown_monthly(range_start, range_end)
        scope = base_scope(range_start, range_end)

        monthly_data = scope
          .group("EXTRACT(YEAR FROM #{LOCAL_PAID_AT})", "EXTRACT(MONTH FROM #{LOCAL_PAID_AT})")
          .select("EXTRACT(YEAR FROM #{LOCAL_PAID_AT}) as yr, EXTRACT(MONTH FROM #{LOCAL_PAID_AT}) as mo, COUNT(*) as orders_count, SUM(total_price) as revenue")

        monthly_hash = monthly_data.each_with_object({}) do |row, hash|
          key = [ row.yr.to_i, row.mo.to_i ]
          hash[key] = { orders: row.orders_count, revenue: row.revenue.to_f.round(2) }
        end

        months = []
        current = range_start.beginning_of_month
        while current <= range_end
          key = [ current.year, current.month ]
          entry = monthly_hash[key] || { orders: 0, revenue: 0.0 }
          avg = entry[:orders] > 0 ? (entry[:revenue] / entry[:orders]).round(2) : 0.0
          month_names = %w[Jan Fev Mar Abr Mai Jun Jul Ago Set Out Nov Dez]
          label = "#{month_names[current.month - 1]}/#{current.strftime('%y')}"
          months << {
            period: current.to_s,
            label: label,
            orders: entry[:orders],
            revenue: entry[:revenue],
            average_ticket: avg
          }
          current = current.next_month
        end

        months
      end
    end
  end
end
