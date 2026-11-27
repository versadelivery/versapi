module Reports
  module Interactors
    class CalculateSalesByItem
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        order_ids = paid_order_ids(parsed_start, parsed_end)
        order_items_scope = OrderItem.where(order_id: order_ids)

        total_revenue = order_items_scope.sum(:total_price).to_f

        context.items = build_items(order_items_scope, total_revenue)
        context.groups = build_groups(order_items_scope, total_revenue)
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

      def build_items(scope, total_revenue)
        scope
          .group(:name)
          .select("name, SUM(quantity) as total_quantity, SUM(total_price) as revenue")
          .order("revenue DESC")
          .map do |row|
            rev = row.revenue.to_f.round(2)
            {
              name: row.name,
              quantity: row.total_quantity.to_i,
              revenue: rev,
              percentage: total_revenue > 0 ? ((rev / total_revenue) * 100).round(1) : 0.0
            }
          end
      end

      def build_groups(scope, total_revenue)
        scope
          .joins(catalog_item: :catalog_group)
          .group("catalog_groups.name")
          .select("catalog_groups.name as group_name, SUM(order_items.quantity) as total_quantity, SUM(order_items.total_price) as revenue")
          .order("revenue DESC")
          .map do |row|
            rev = row.revenue.to_f.round(2)
            {
              name: row.group_name,
              quantity: row.total_quantity.to_i,
              revenue: rev,
              percentage: total_revenue > 0 ? ((rev / total_revenue) * 100).round(1) : 0.0
            }
          end
      end
    end
  end
end
