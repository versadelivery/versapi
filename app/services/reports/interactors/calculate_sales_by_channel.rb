module Reports
  module Interactors
    class CalculateSalesByChannel
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      CHANNELS = {
        "delivery" => { label: "Delivery", color: "#3b82f6" },
        "counter" => { label: "Balcão", color: "#10b981" },
        "table" => { label: "Mesa", color: "#f59e0b" }
      }.freeze

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)

        total_orders = scope.count
        total_revenue = scope.sum(:total_price).to_f.round(2)

        delivery_scope = scope.where(withdrawal: false, table_session_id: nil)
        counter_scope = scope.where(withdrawal: true)
        table_scope = scope.where.not(table_session_id: nil)

        raw = {
          "delivery" => aggregate(delivery_scope),
          "counter" => aggregate(counter_scope),
          "table" => aggregate(table_scope)
        }

        context.data = raw.map do |key, entry|
          channel = CHANNELS[key]
          {
            key: key,
            label: channel[:label],
            color: channel[:color],
            orders: entry[:orders],
            revenue: entry[:revenue],
            average_ticket: entry[:orders] > 0 ? (entry[:revenue] / entry[:orders]).round(2) : 0.0,
            order_percentage: total_orders > 0 ? ((entry[:orders].to_f / total_orders) * 100).round(1) : 0.0,
            revenue_percentage: total_revenue > 0 ? ((entry[:revenue] / total_revenue) * 100).round(1) : 0.0
          }
        end

        context.summary = {
          total_orders: total_orders,
          total_revenue: total_revenue,
          top_channel: find_top_channel(context.data)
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

      def aggregate(scope)
        {
          orders: scope.count,
          revenue: scope.sum(:total_price).to_f.round(2)
        }
      end

      def find_top_channel(data)
        top = data.max_by { |d| d[:revenue] }
        return nil if top.nil? || top[:orders] == 0
        { label: top[:label], orders: top[:orders], revenue: top[:revenue] }
      end
    end
  end
end
