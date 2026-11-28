module Billing
  module Interactors
    class CalculateMonthlyRevenue
      include Interactor
      include SentryCapturable

      delegate :shop, :reference_year, :reference_month, to: :context

      def call
        context.monthly_revenue = calculate_revenue
      end

      private

      def calculate_revenue
        start_date = Date.new(reference_year, reference_month, 1).beginning_of_day
        end_date = start_date.end_of_month.end_of_day

        # Entregue conta como faturado mesmo sem a baixa do pagamento (Order::REPORT_AT_SQL); cancelado nunca conta
        billed = shop.orders
                     .reported_between(start_date, end_date)
                     .where.not(status: :cancelled)
                     .sum(:total_price)

        awaiting_pix = shop.orders
                           .where(created_at: start_date..end_date)
                           .where(paid_at: nil)
                           .where.not(status: [ :cancelled, :delivered ])
                           .where(
                             "payment_method = :asaas_pix OR (payment_method = :manual_pix AND manual_pix_payment_moment = :on_order)",
                             asaas_pix: Order.payment_methods[:asaas_pix],
                             manual_pix: Order.payment_methods[:manual_pix],
                             on_order: ShopPaymentConfig.manual_pix_payment_moments[:on_order]
                           )
                           .sum(:total_price)

        billed + awaiting_pix
      end
    end
  end
end
