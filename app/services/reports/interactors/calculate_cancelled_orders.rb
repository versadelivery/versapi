module Reports
  module Interactors
    class CalculateCancelledOrders
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      PAYMENT_LABELS = {
        "cash" => "Dinheiro", "debit" => "Débito", "credit" => "Crédito", "manual_pix" => "Pix",
        "asaas_pix" => "PIX Automático", "store_credit" => "Fiado/Crediário", "food_voucher" => "Vale alimentação / refeição"
      }.freeze

      REASON_LABELS = {
        "client_requested" => "Cliente pediu",
        "payment_rejected" => "Pagamento recusado",
        "out_of_stock" => "Sem estoque",
        "delivery_unavailable" => "Entrega indisponível",
        "other" => "Outro",
        "address_not_found" => "Endereço não encontrado",
        "customer_absent" => "Cliente ausente",
        "customer_refused" => "Cliente recusou",
        "delivery_area_unsafe" => "Área de entrega insegura",
        "delivery_refused_no_payment" => "Entrega recusada: sem pagamento"
      }.freeze

      def call
        validate_params!

        orders = fetch_orders(Date.parse(start_date), Date.parse(end_date))

        context.cancellations = build_cancellations(orders)
        context.summary = build_summary(orders)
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

      def fetch_orders(range_start, range_end)
        shop.orders
            .where(status: :cancelled)
            .where(cancelled_at: range_start.beginning_of_day..range_end.end_of_day)
            .includes(:customer, :cancelled_by_user)
            .order(cancelled_at: :desc)
            .to_a
      end

      def build_cancellations(orders)
        orders.map do |order|
          {
            order_id: order.id,
            date_label: order.cancelled_at.strftime("%d/%m/%Y %H:%M"),
            customer_name: order.customer&.name,
            total_price: order.total_price.to_f.round(2),
            payment_method: PAYMENT_LABELS.fetch(order.payment_method.to_s, order.payment_method.to_s),
            paid: order.paid_at.present?,
            reason_type: REASON_LABELS.fetch(order.cancellation_reason_type.to_s, order.cancellation_reason_type.to_s),
            reason: order.cancellation_reason.presence,
            user_name: order.cancelled_by_user&.name || "Não registrado"
          }
        end
      end

      def build_summary(orders)
        {
          total_cancelled: orders.size,
          total_value: orders.sum { |o| o.total_price.to_d }.to_f.round(2),
          paid_cancelled: orders.count { |o| o.paid_at.present? }
        }
      end
    end
  end
end
