module Reports
  module Interactors
    class CalculateDiscountedOrders
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)
        discounted_scope = scope.where("discount_amount > 0")

        context.orders = build_orders(discounted_scope)
        context.summary = build_summary(scope, discounted_scope)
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

      def build_orders(scope)
        scope.includes(:coupon)
             .order(discount_amount: :desc)
             .map do |order|
          {
            id: order.id,
            date_label: (order.paid_at || order.delivered_at || order.updated_at).strftime("%d/%m/%Y"),
            total_items_price: order.total_items_price.to_f.round(2),
            discount_amount: order.discount_amount.to_f.round(2),
            total_price: order.total_price.to_f.round(2),
            coupon_code: order.coupon&.code,
            payment_method_label: payment_label(order.payment_method)
          }
        end
      end

      def build_summary(all_scope, discounted_scope)
        total_orders = all_scope.count
        total_discounted = discounted_scope.count
        total_discount = discounted_scope.sum(:discount_amount).to_f.round(2)
        avg_discount = total_discounted > 0 ? (total_discount / total_discounted).round(2) : 0.0
        percentage = total_orders > 0 ? ((total_discounted.to_f / total_orders) * 100).round(1) : 0.0

        {
          total_discounted_orders: total_discounted,
          total_discount: total_discount,
          average_discount: avg_discount,
          discount_percentage: percentage
        }
      end

      def payment_label(method)
        {
          "cash" => "Dinheiro",
          "debit" => "Débito",
          "credit" => "Crédito",
          "manual_pix" => "Pix",
          "asaas_pix" => "PIX Automático",
          "store_credit" => "Fiado/Crediário",
          "food_voucher" => "Vale alimentação / refeição"
        }[method] || method
      end
    end
  end
end
