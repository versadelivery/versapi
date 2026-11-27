module Reports
  module Interactors
    class CalculateWeeklySummary
      include Interactor
      include SentryCapturable

      # data do relatório (pago ou entregue) fica em UTC; bucket by São Paulo local time
      LOCAL_PAID_AT = "(#{Order::REPORT_AT_SQL} AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')".freeze

      delegate :shop, to: :context

      WEEKDAY_LABELS = {
        0 => "Dom", 1 => "Seg", 2 => "Ter", 3 => "Qua",
        4 => "Qui", 5 => "Sex", 6 => "Sáb"
      }.freeze

      def call
        raise "Shop é obrigatório" if shop.nil?

        now = Date.current
        current_start = now.beginning_of_week(:monday)
        current_end = now
        previous_start = current_start - 7.days
        previous_end = current_end - 7.days

        current_orders = paid_orders(current_start, current_end)
        previous_orders = paid_orders(previous_start, previous_end)

        current_week = build_current_week(current_orders, current_start, current_end)
        previous_week = build_previous_week(previous_orders, previous_start, previous_end)
        comparison = build_comparison(current_week, previous_week)

        context.current_week = current_week
        context.previous_week = previous_week
        context.comparison = comparison
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def paid_orders(range_start, range_end)
        shop.orders
            .reported_between(range_start.beginning_of_day, range_end.end_of_day)
            .where.not(status: :cancelled)
      end

      def build_current_week(orders, start_date, end_date)
        total_revenue = orders.sum(:total_price).to_f.round(2)
        total_orders = orders.count
        average_ticket = total_orders > 0 ? (total_revenue / total_orders).round(2) : 0.0

        best_day = find_best_day(orders)
        top_product = find_top_product(orders)

        {
          start_date: start_date.to_s,
          end_date: end_date.to_s,
          total_revenue: total_revenue,
          total_orders: total_orders,
          average_ticket: average_ticket,
          best_day: best_day,
          top_product: top_product
        }
      end

      def build_previous_week(orders, start_date, end_date)
        total_revenue = orders.sum(:total_price).to_f.round(2)
        total_orders = orders.count
        average_ticket = total_orders > 0 ? (total_revenue / total_orders).round(2) : 0.0

        {
          start_date: start_date.to_s,
          end_date: end_date.to_s,
          total_revenue: total_revenue,
          total_orders: total_orders,
          average_ticket: average_ticket
        }
      end

      def find_best_day(orders)
        daily = orders
          .group("DATE(#{LOCAL_PAID_AT})")
          .select("DATE(#{LOCAL_PAID_AT}) as day, SUM(total_price) as revenue, COUNT(*) as order_count")

        best = daily.max_by { |d| d.revenue.to_f }
        return nil unless best

        date = best.day.to_date
        label = "#{WEEKDAY_LABELS[date.wday]} #{date.strftime('%d/%m')}"

        {
          date: date.to_s,
          label: label,
          revenue: best.revenue.to_f.round(2),
          orders: best.order_count.to_i
        }
      end

      def find_top_product(orders)
        order_ids = orders.pluck(:id)
        return nil if order_ids.empty?

        top = OrderItem
          .where(order_id: order_ids)
          .group(:name)
          .select("name, SUM(quantity) as total_quantity, SUM(total_price) as revenue")
          .order("total_quantity DESC")
          .first

        return nil unless top

        {
          name: top.name,
          quantity: top.total_quantity.to_i,
          revenue: top.revenue.to_f.round(2)
        }
      end

      def build_comparison(current, previous)
        {
          revenue_variation: calculate_variation(current[:total_revenue], previous[:total_revenue]),
          orders_variation: calculate_variation(current[:total_orders].to_f, previous[:total_orders].to_f),
          ticket_variation: calculate_variation(current[:average_ticket], previous[:average_ticket])
        }
      end

      def calculate_variation(current_value, previous_value)
        return nil if previous_value.nil? || previous_value == 0
        ((current_value - previous_value) / previous_value * 100).round(2)
      end
    end
  end
end
