module Reports
  module Interactors
    class CalculateCouponUsage
      include Interactor
      include SentryCapturable

      delegate :shop, :start_date, :end_date, to: :context

      DISCOUNT_TYPE_LABELS = {
        "fixed_value" => "Valor Fixo",
        "percentage" => "Percentual"
      }.freeze

      def call
        validate_params!

        parsed_start = Date.parse(start_date)
        parsed_end = Date.parse(end_date)

        scope = base_scope(parsed_start, parsed_end)

        context.coupons = build_coupons(scope)
        context.summary = build_summary(scope)
      rescue ArgumentError => e
        capture_and_fail!(e, message: "Formato de data inválido: #{e.message}")
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def validate_params!
        raise "Shop é obrigatório" if shop.nil?
        raise "Data de início é obrigatória" if start_date.blank?
        raise "Data de fim é obrigatória" if end_date.blank?
      end

      def base_scope(range_start, range_end)
        shop.orders
            .reported_between(range_start.beginning_of_day, range_end.end_of_day)
            .where.not(status: :cancelled)
            .where.not(coupon_id: nil)
      end

      def build_coupons(scope)
        scope
          .joins(:coupon)
          .group("coupons.id, coupons.code, coupons.discount_type, coupons.value")
          .select(
            "coupons.code",
            "coupons.discount_type",
            "coupons.value",
            "COUNT(orders.id) as usage_count_period",
            "SUM(orders.discount_amount) as total_discount_given",
            "SUM(orders.total_price) as total_orders_revenue"
          )
          .order("usage_count_period DESC")
          .map do |row|
            discount_type_key = Coupon.discount_types.key(row.discount_type.to_i) || row.discount_type.to_s
            {
              code: row.code,
              discount_type_label: DISCOUNT_TYPE_LABELS[discount_type_key] || discount_type_key,
              value: row.value.to_f.round(2),
              usage_count_period: row.usage_count_period.to_i,
              total_discount_given: row.total_discount_given.to_f.round(2),
              total_orders_revenue: row.total_orders_revenue.to_f.round(2)
            }
          end
      end

      def build_summary(scope)
        total_orders = scope.count
        total_coupons = scope.distinct.count(:coupon_id)
        total_discount = scope.sum(:discount_amount).to_f.round(2)
        avg_discount = total_orders > 0 ? (total_discount / total_orders).round(2) : 0.0

        {
          total_coupons_used: total_coupons,
          total_orders_with_coupon: total_orders,
          total_discount_given: total_discount,
          average_discount_per_order: avg_discount
        }
      end
    end
  end
end
