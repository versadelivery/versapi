module Reports
  module Interactors
    class CalculatePaymentMethods
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      LABELS = {
        "cash" => "Dinheiro",
        "debit" => "Débito",
        "credit" => "Crédito",
        "manual_pix" => "PIX",
        "asaas_pix" => "PIX Automático",
        "store_credit" => "Fiado/Crediário"
      }.freeze

      COLORS = {
        "cash" => "#22c55e",
        "debit" => "#3b82f6",
        "credit" => "#a855f7",
        "manual_pix" => "#06b6d4",
        "asaas_pix" => "#0891b2",
        "store_credit" => "#f59e0b"
      }.freeze

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)

        total_orders = scope.count
        total_revenue = scope.sum(:total_price).to_f.round(2)

        single = scope.where.not(id: OrderPayment.select(:order_id))
                      .group(:payment_method)
                      .select("payment_method, COUNT(*) as order_count, SUM(total_price) as revenue")
        # Pedido dividido: cada forma recebe só a parte que pagou
        split = OrderPayment.where(order_id: scope.select(:id))
                            .group(:payment_method)
                            .select("payment_method, COUNT(*) as order_count, SUM(amount) as revenue")

        totals = Hash.new { |h, k| h[k] = { order_count: 0, revenue: 0.0 } }
        (single.to_a + split.to_a).each do |row|
          totals[row.payment_method][:order_count] += row.order_count.to_i
          totals[row.payment_method][:revenue] += row.revenue.to_f
        end

        context.data = totals.map do |key, row|
          rev = row[:revenue].round(2)
          {
            key: key,
            label: LABELS[key] || key,
            color: COLORS[key] || "#6b7280",
            order_count: row[:order_count],
            revenue: rev,
            order_percentage: total_orders > 0 ? ((row[:order_count].to_f / total_orders) * 100).round(1) : 0.0,
            revenue_percentage: total_revenue > 0 ? ((rev / total_revenue) * 100).round(1) : 0.0
          }
        end.sort_by { |item| -item[:revenue] }

        context.summary = {
          total_orders: total_orders,
          total_revenue: total_revenue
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
