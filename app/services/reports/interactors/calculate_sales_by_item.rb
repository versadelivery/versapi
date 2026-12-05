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
        context.sub_items = build_sub_items(order_ids, total_revenue)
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

      # Cada escolha de montagem, adicional e complemento vira um sub item "Nome - Tamanho", onde Tamanho é o
      # que vem depois do último " - " no nome do item pai (ou o nome inteiro, se não houver). É um detalhamento
      # do item pai: não soma de novo no faturamento total.
      def build_sub_items(order_ids, total_revenue)
        sub_item_rows(order_ids).group_by(&:first).map do |label, list|
          revenue = list.sum { |_, _, price, qty| price.to_d * qty.to_i }.to_f.round(2)
          {
            name: label,
            kind: list.first[1],
            quantity: list.sum { |_, _, _, qty| qty.to_i },
            revenue: revenue,
            percentage: total_revenue > 0 ? ((revenue / total_revenue) * 100).round(1) : 0.0
          }
        end.sort_by { |row| -row[:revenue] }
      end

      def sub_item_rows(order_ids)
        in_orders = { order_items: { order_id: order_ids } }
        steps = OrderItemStep.joins(:order_item).where(in_orders)
                             .pluck("order_item_steps.value", "order_item_steps.price", "order_items.name", "order_items.quantity")
                             .map { |name, price, parent, qty| [ sub_item_label(name, parent), "step", price, qty ] }
        extras = OrderItemExtra.joins(:order_item).where(in_orders)
                               .pluck("order_item_extras.name", "order_item_extras.price", "order_items.name", "order_items.quantity")
                               .map { |name, price, parent, qty| [ sub_item_label(name, parent), "extra", price, qty ] }
        complements = OrderItemComplement.joins(:order_item, :catalog_complement_option).where(in_orders)
                                         .pluck("catalog_complement_options.name", "catalog_complement_options.price", "order_items.name", "order_items.quantity")
                                         .map { |name, price, parent, qty| [ sub_item_label(name, parent), "complement", price, qty ] }
        steps + extras + complements
      end

      def sub_item_label(name, parent_name)
        size = parent_name.to_s.split(" - ").last.to_s.strip
        size.present? ? "#{name} - #{size}" : name.to_s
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
