module Reports
  module Interactors
    class CalculateDeliveryFees
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)

        context.data = build_data(scope)
        context.summary = build_summary(scope)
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
            .where.not(delivery_person: [ nil, "" ])
            .where("delivery_fee > 0")
      end

      def build_data(scope)
        scope
          .group(:delivery_person)
          .select("delivery_person, COUNT(*) as order_count, SUM(delivery_fee) as total_fees, AVG(delivery_fee) as average_fee")
          .order("total_fees DESC")
          .map do |row|
            {
              delivery_person: row.delivery_person,
              order_count: row.order_count.to_i,
              total_fees: row.total_fees.to_f.round(2),
              average_fee: row.average_fee.to_f.round(2)
            }
          end
      end

      def build_summary(scope)
        total_deliveries = scope.count
        total_fees = scope.sum(:delivery_fee).to_f.round(2)
        avg_fee = total_deliveries > 0 ? (total_fees / total_deliveries).round(2) : 0.0
        total_drivers = scope.distinct.count(:delivery_person)

        {
          total_deliveries: total_deliveries,
          total_fees: total_fees,
          average_fee: avg_fee,
          total_drivers: total_drivers
        }
      end
    end
  end
end
