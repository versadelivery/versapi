module Reports
  module Interactors
    class CalculateMonthlyRevenue
      include Interactor
      include SentryCapturable

      # data do relatório (pago ou entregue) fica em UTC; bucket by São Paulo local time
      LOCAL_PAID_AT = "(#{Order::REPORT_AT_SQL} AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')".freeze

      delegate :shop, :months, to: :context

      MONTH_LABELS = {
        1 => "Jan", 2 => "Fev", 3 => "Mar", 4 => "Abr",
        5 => "Mai", 6 => "Jun", 7 => "Jul", 8 => "Ago",
        9 => "Set", 10 => "Out", 11 => "Nov", 12 => "Dez"
      }.freeze

      def call
        period = months || 12
        now = Date.current

        revenues = fetch_revenues(now, period)
        data = build_data_with_variation(revenues, now, period)

        context.data = data
        context.summary = build_summary(data, now)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def fetch_revenues(now, period)
        start_date = (now - (period - 1).months).beginning_of_month.beginning_of_day
        end_date = now.end_of_month.end_of_day

        shop.orders
            .reported_between(start_date, end_date)
            .where.not(status: :cancelled)
            .group("EXTRACT(YEAR FROM #{LOCAL_PAID_AT})::integer", "EXTRACT(MONTH FROM #{LOCAL_PAID_AT})::integer")
            .sum(:total_price)
      end

      def build_data_with_variation(revenues, now, period)
        data = []
        previous_revenue = nil

        period.times do |i|
          date = (now - (period - 1 - i).months)
          year = date.year
          month = date.month
          revenue = revenues[[ year, month ]] || 0.0
          label = "#{MONTH_LABELS[month]}/#{year.to_s[-2..]}"

          variation = if previous_revenue && previous_revenue > 0
            ((revenue - previous_revenue) / previous_revenue * 100).round(1)
          end

          data << {
            year: year,
            month: month,
            label: label,
            revenue: revenue.to_f.round(2),
            variation_percentage: variation
          }

          previous_revenue = revenue
        end

        data
      end

      def build_summary(data, now)
        revenues = data.map { |d| d[:revenue] }
        total = revenues.sum
        best = data.max_by { |d| d[:revenue] }
        current_month_label = "#{MONTH_LABELS[now.month]}/#{now.year.to_s[-2..]}"
        current = data.find { |d| d[:year] == now.year && d[:month] == now.month }

        {
          total_revenue: total.round(2),
          average_monthly: data.any? ? (total / data.size).round(2) : 0.0,
          best_month: best ? { label: best[:label], revenue: best[:revenue] } : nil,
          current_month: current ? { label: current[:label], revenue: current[:revenue] } : { label: current_month_label, revenue: 0.0 }
        }
      end
    end
  end
end
