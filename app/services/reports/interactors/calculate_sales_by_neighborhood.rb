module Reports
  module Interactors
    class CalculateSalesByNeighborhood
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      # Taxa por bairro: o texto fica vazio e o nome vem do bairro cadastrado na loja
      NAME_SQL = "COALESCE(NULLIF(order_addresses.neighborhood, ''), shop_delivery_neighborhoods.name)".freeze

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)

        total_orders = scope.count
        total_revenue = scope.sum(:total_price).to_f.round(2)

        neighborhood_data = scope
          .joins(:order_address)
          .joins("LEFT JOIN shop_delivery_neighborhoods ON shop_delivery_neighborhoods.id = order_addresses.shop_delivery_neighborhood_id")
          .where("#{NAME_SQL} IS NOT NULL")
          .group(Arel.sql(NAME_SQL))
          .select(Arel.sql("#{NAME_SQL} AS neighborhood, COUNT(*) as order_count, SUM(orders.total_price) as revenue"))
          .order("revenue DESC")

        context.data = neighborhood_data.map do |row|
          rev = row.revenue.to_f.round(2)
          {
            neighborhood: row.neighborhood,
            orders: row.order_count.to_i,
            revenue: rev,
            average_ticket: row.order_count.to_i > 0 ? (rev / row.order_count.to_i).round(2) : 0.0,
            order_percentage: total_orders > 0 ? ((row.order_count.to_f / total_orders) * 100).round(1) : 0.0,
            revenue_percentage: total_revenue > 0 ? ((rev / total_revenue) * 100).round(1) : 0.0
          }
        end

        context.summary = {
          total_orders: total_orders,
          total_revenue: total_revenue,
          total_neighborhoods: context.data.size,
          top_neighborhood: context.data.first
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
