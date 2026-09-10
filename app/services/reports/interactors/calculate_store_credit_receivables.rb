module Reports
  module Interactors
    class CalculateStoreCreditReceivables
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        context.fail!(error: "Shop é obrigatório") if shop.nil?

        orders = base_scope
        orders = apply_period(orders)

        rows = build_rows(orders)
        context.customers = rows.sort_by { |row| -row[:outstanding_amount] }
        context.summary = build_summary(rows)
      rescue ArgumentError => e
        capture_and_fail!(e, message: "Formato de data inválido: #{e.message}")
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def base_scope
        shop.orders
            .includes(:customer)
            .where(payment_method: :store_credit, paid_at: nil)
            .where.not(status: :cancelled)
      end

      def apply_period(scope)
        return scope if start_date.blank? || end_date.blank?

        range_start = Date.parse(start_date).beginning_of_day
        range_end = Date.parse(end_date).end_of_day
        scope.where(created_at: range_start..range_end)
      end

      def build_rows(orders)
        grouped = orders.group_by { |order| customer_key(order) }

        grouped.map do |_key, customer_orders|
          first_order = customer_orders.first
          {
            customer_id: first_order.customer_id,
            name: customer_name(first_order),
            phone: customer_phone(first_order),
            open_orders_count: customer_orders.size,
            outstanding_amount: customer_orders.sum { |order| order.total_price.to_f }.round(2),
            oldest_order_at: customer_orders.map(&:created_at).min,
            last_order_at: customer_orders.map(&:created_at).max,
            orders: customer_orders.sort_by(&:created_at).map { |order| order_payload(order) }
          }
        end
      end

      def customer_key(order)
        return "customer:#{order.customer_id}" if order.customer_id.present?

        "manual:#{order.customer_name}:#{order.customer_phone}"
      end

      def customer_name(order)
        order.customer&.name || order.customer_name.presence || "Cliente sem nome"
      end

      def customer_phone(order)
        order.customer&.cellphone || order.customer_phone
      end

      def order_payload(order)
        {
          id: order.id,
          date_label: order.created_at.strftime("%d/%m/%Y %H:%M"),
          total_price: order.total_price.to_f.round(2),
          status: order.status
        }
      end

      def build_summary(rows)
        {
          total_outstanding: rows.sum { |row| row[:outstanding_amount] }.round(2),
          total_customers: rows.size,
          total_open_orders: rows.sum { |row| row[:open_orders_count] },
          average_debt_per_customer: rows.any? ? (rows.sum { |row| row[:outstanding_amount] } / rows.size).round(2) : 0.0
        }
      end
    end
  end
end
