module Reports
  module Interactors
    class CalculateItemProfitability
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        order_ids = paid_order_ids(parsed_start, parsed_end)
        scope = OrderItem.where(order_id: order_ids).joins(:catalog_item)

        context.items = build_items(scope)
        context.summary = build_summary(context.items)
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

      def paid_order_ids(range_start, range_end)
        shop.orders
            .reported_between(range_start.beginning_of_day, range_end.end_of_day)
            .where.not(status: :cancelled)
            .pluck(:id)
      end

      # Item por unidade: custo x quantidade. Item por kg/g: custo (do kg) x peso total da linha; o peso da
      # etiqueta (weight_total) já soma todas as unidades, então a quantidade não multiplica de novo.
      COST_MULTIPLIER = "CASE WHEN order_items.item_type IN (1, 2) AND order_items.weight IS NOT NULL "                         "THEN order_items.weight * (CASE WHEN order_items.weight_total THEN 1 ELSE COALESCE(order_items.quantity, 1) END) "                         "ELSE order_items.quantity END".freeze

      def build_items(scope)
        rows = scope
          .group("order_items.name")
          .pluck(
            Arel.sql("order_items.name"),
            Arel.sql("SUM(order_items.quantity)"),
            Arel.sql("SUM(order_items.total_price)"),
            Arel.sql("SUM(COALESCE(catalog_items.cost, 0) * #{COST_MULTIPLIER})"),
            Arel.sql("BOOL_AND(catalog_items.cost IS NOT NULL AND catalog_items.cost > 0)")
          )

        rows.map do |item_name, qty, rev_raw, cost_raw, has_cost|
          rev = rev_raw.to_f.round(2)
          cost = cost_raw.to_f.round(2)
          profit = (rev - cost).round(2)
          margin = if has_cost && rev > 0
                     ((profit / rev) * 100).round(1)
          end

          {
            name: item_name,
            quantity_sold: qty.to_i,
            revenue: rev,
            total_cost: cost,
            profit: profit,
            margin_percentage: margin
          }
        end.sort_by { |i| -i[:profit] }
      end

      def build_summary(items)
        total_revenue = items.sum { |i| i[:revenue] }
        total_cost = items.sum { |i| i[:total_cost] }
        total_profit = (total_revenue - total_cost).round(2)
        overall_margin = total_revenue > 0 ? ((total_profit / total_revenue) * 100).round(1) : 0.0
        items_without_cost = items.count { |i| i[:margin_percentage].nil? }

        {
          total_revenue: total_revenue.round(2),
          total_cost: total_cost.round(2),
          total_profit: total_profit,
          overall_margin_percentage: overall_margin,
          items_without_cost: items_without_cost
        }
      end
    end
  end
end
