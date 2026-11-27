module Reports
  module Interactors
    class CalculateSalesByUser
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        orders = paid_orders_with_user(parsed_start, parsed_end)

        context.data = build_data(orders)
        context.summary = build_summary(context.data)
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

      def paid_orders_with_user(range_start, range_end)
        shop.orders
            .reported_between(range_start.beginning_of_day, range_end.end_of_day)
            .where.not(status: :cancelled)
            .where.not(created_by_user_id: nil)
            .joins("INNER JOIN users ON users.id = orders.created_by_user_id")
            .group("users.id, users.name, users.role")
            .select(
              "users.id as user_id",
              "users.name as user_name",
              "users.role as user_role",
              "COUNT(orders.id) as order_count",
              "SUM(orders.total_price) as revenue"
            )
            .order("SUM(orders.total_price) DESC")
      end

      def build_data(rows)
        rows.map do |row|
          rev = row.revenue.to_f.round(2)
          count = row.order_count.to_i
          {
            user_name: row.user_name,
            user_role: row.user_role,
            order_count: count,
            revenue: rev,
            average_ticket: count > 0 ? (rev / count).round(2) : 0.0
          }
        end
      end

      def build_summary(data)
        {
          total_users: data.length,
          total_orders: data.sum { |d| d[:order_count] },
          total_revenue: data.sum { |d| d[:revenue] }.round(2)
        }
      end
    end
  end
end
