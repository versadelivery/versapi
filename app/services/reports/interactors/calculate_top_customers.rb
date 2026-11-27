module Reports
  module Interactors
    class CalculateTopCustomers
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)

        registered = fetch_registered_customers(scope)
        manual = fetch_manual_customers(scope)

        all_customers = (registered + manual).sort_by { |c| -c[:total_spent] }

        total_revenue = all_customers.sum { |c| c[:total_spent] }
        total_unique = all_customers.size
        avg_per_customer = total_unique > 0 ? (total_revenue / total_unique).round(2) : 0.0

        context.customers = all_customers
        context.summary = {
          total_unique_customers: total_unique,
          total_revenue: total_revenue.round(2),
          average_per_customer: avg_per_customer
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

      def fetch_registered_customers(scope)
        rows = scope
          .where.not(customer_id: nil)
          .joins(:customer)
          .group("orders.customer_id, customers.name, customers.cellphone")
          .select("orders.customer_id, customers.name as customer_name, customers.cellphone as customer_phone, COUNT(*) as order_count, SUM(orders.total_price) as total_spent")

        rows.map do |row|
          {
            name: row.customer_name,
            phone: row.customer_phone,
            order_count: row.order_count.to_i,
            total_spent: row.total_spent.to_f.round(2)
          }
        end
      end

      def fetch_manual_customers(scope)
        rows = scope
          .where(customer_id: nil)
          .where.not(customer_name: [ nil, "" ])
          .group(:customer_name, :customer_phone)
          .select("orders.customer_name, orders.customer_phone, COUNT(*) as order_count, SUM(orders.total_price) as total_spent")

        rows.map do |row|
          {
            name: row.customer_name,
            phone: row.customer_phone,
            order_count: row.order_count.to_i,
            total_spent: row.total_spent.to_f.round(2)
          }
        end
      end
    end
  end
end
