module Reports
  module Interactors
    class CalculateSalesByWeekday
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      WEEKDAY_LABELS = {
        0 => "Domingo",
        1 => "Segunda",
        2 => "Terça",
        3 => "Quarta",
        4 => "Quinta",
        5 => "Sexta",
        6 => "Sábado"
      }.freeze

      WEEKDAY_SHORT = {
        0 => "Dom",
        1 => "Seg",
        2 => "Ter",
        3 => "Qua",
        4 => "Qui",
        5 => "Sex",
        6 => "Sáb"
      }.freeze

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)

        total_orders = scope.count
        total_revenue = scope.sum(:total_price).to_f.round(2)

        # PostgreSQL EXTRACT(DOW) returns 0=Sunday, 1=Monday, ..., 6=Saturday
        quoted_tz = ActiveRecord::Base.connection.quote(Time.zone.tzinfo.identifier)

        weekday_data = scope
          .group(Arel.sql("EXTRACT(DOW FROM #{Order::REPORT_AT_SQL} AT TIME ZONE 'UTC' AT TIME ZONE #{quoted_tz})"))
          .select(Arel.sql("EXTRACT(DOW FROM #{Order::REPORT_AT_SQL} AT TIME ZONE 'UTC' AT TIME ZONE #{quoted_tz}) as dow, COUNT(*) as order_count, SUM(total_price) as revenue"))

        weekday_hash = weekday_data.each_with_object({}) do |row, hash|
          hash[row.dow.to_i] = { orders: row.order_count.to_i, revenue: row.revenue.to_f.round(2) }
        end

        context.data = (0..6).map do |dow|
          entry = weekday_hash[dow] || { orders: 0, revenue: 0.0 }
          avg_ticket = entry[:orders] > 0 ? (entry[:revenue] / entry[:orders]).round(2) : 0.0
          {
            weekday: dow,
            label: WEEKDAY_LABELS[dow],
            short_label: WEEKDAY_SHORT[dow],
            orders: entry[:orders],
            revenue: entry[:revenue],
            average_ticket: avg_ticket,
            order_percentage: total_orders > 0 ? ((entry[:orders].to_f / total_orders) * 100).round(1) : 0.0,
            revenue_percentage: total_revenue > 0 ? ((entry[:revenue] / total_revenue) * 100).round(1) : 0.0
          }
        end

        best = context.data.max_by { |d| d[:orders] }

        context.summary = {
          total_orders: total_orders,
          total_revenue: total_revenue,
          best_day: best && best[:orders] > 0 ? { label: best[:label], orders: best[:orders], revenue: best[:revenue] } : nil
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
    end
  end
end
