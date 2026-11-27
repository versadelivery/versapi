module Reports
  module Interactors
    class CalculateSalesByDeliveryPerson
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!
        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)
        context.data = paid_orders_by_delivery_person(parsed_start, parsed_end)
        context.summary = {
          total_delivery_people: context.data.length,
          total_orders: context.data.sum { |row| row[:order_count] },
          total_revenue: context.data.sum { |row| row[:revenue] }.round(2)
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

      def paid_orders_by_delivery_person(range_start, range_end)
        shop.orders
            .reported_between(range_start.beginning_of_day, range_end.end_of_day)
            .where.not(status: :cancelled, delivery_person_user_id: nil)
            .joins("INNER JOIN users ON users.id = orders.delivery_person_user_id")
            .group("users.id, users.name")
            .select("users.id AS delivery_person_id, users.name AS delivery_person_name, COUNT(orders.id) AS order_count, SUM(orders.total_price) AS revenue")
            .order("SUM(orders.total_price) DESC")
            .map do |row|
          count = row.order_count.to_i
          revenue = row.revenue.to_f.round(2)
          {
            delivery_person_id: row.delivery_person_id,
            delivery_person_name: row.delivery_person_name,
            order_count: count,
            revenue: revenue,
            average_ticket: count.positive? ? (revenue / count).round(2) : 0.0
          }
        end
      end
    end
  end
end
