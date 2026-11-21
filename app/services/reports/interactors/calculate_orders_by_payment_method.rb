module Reports
  module Interactors
    class CalculateOrdersByPaymentMethod
      include Interactor

      delegate :shop, :date, to: :context

      LABELS = {
        "cash"       => "Dinheiro",
        "debit"      => "Débito",
        "credit"     => "Crédito",
        "manual_pix" => "PIX",
        "asaas_pix"  => "PIX Online",
        "store_credit" => "Fiado/Crediário",
        "split"      => "Dividido (2 formas)"
      }.freeze

      COLORS = {
        "cash"       => "#22c55e",
        "debit"      => "#3b82f6",
        "credit"     => "#a855f7",
        "manual_pix" => "#06b6d4",
        "asaas_pix"  => "#0ea5e9",
        "store_credit" => "#f59e0b",
        "split"      => "#64748b"
      }.freeze

      STATUS_LABELS = {
        "received"          => "Recebido",
        "accepted"          => "Aceito",
        "in_analysis"       => "Em análise",
        "in_preparation"    => "Em preparo",
        "ready"             => "Pronto",
        "left_for_delivery" => "Saiu p/ entrega",
        "delivered"         => "Entregue",
        "cancelled"         => "Cancelado"
      }.freeze

      def call
        validate_params!
        orders = fetch_orders(parsed_date)
        context.data    = build_data(orders)
        context.summary = build_summary(orders)
      rescue ArgumentError => e
        context.fail!(error: "Formato de data inválido: #{e.message}")
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def validate_params!
        context.fail!(error: "Shop é obrigatório") if shop.nil?
      end

      def parsed_date
        date.present? ? Date.parse(date) : Date.current
      end

      def fetch_orders(target_date)
        shop.orders
            .where(created_at: target_date.beginning_of_day..target_date.end_of_day)
            .where.not(status: :cancelled)
            .order(created_at: :asc)
            .includes(:customer, :order_payments)
      end

      def build_data(orders)
        orders.group_by { |o| o.order_payments.any? ? "split" : o.payment_method }
              .map { |method, group| build_group(method, group) }
              .sort_by { |g| -g[:total_revenue] }
      end

      def build_group(payment_method, group_orders)
        key = payment_method.to_s
        { payment_method: key, label: LABELS[key] || key, color: COLORS[key] || "#6b7280",
          order_count: group_orders.size, total_revenue: group_revenue(group_orders),
          orders: group_orders.map { |o| serialize_order(o) } }
      end

      def group_revenue(orders)
        orders.sum { |o| o.total_price.to_f }.round(2)
      end

      def build_summary(orders)
        { total_orders: orders.size,
          total_revenue: orders.sum(:total_price).to_f.round(2),
          date: parsed_date.to_s }
      end

      def serialize_order(order)
        { id: order.id, customer_name: resolve_customer_name(order),
          total_price: order.total_price.to_f.round(2),
          status: order.status.to_s, status_label: STATUS_LABELS[order.status.to_s] || order.status.to_s,
          time_label: order.created_at.strftime("%H:%M"), withdrawal: order.withdrawal,
          paid_at: order.paid_at&.iso8601 }
      end

      def resolve_customer_name(order)
        order.customer&.name.presence || order.customer_name.presence || "Cliente"
      end
    end
  end
end
