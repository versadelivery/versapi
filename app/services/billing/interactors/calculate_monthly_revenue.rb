module Billing
  module Interactors
    class CalculateMonthlyRevenue
      include Interactor
      include SentryCapturable

      delegate :group, :shop, :reference_year, :reference_month, to: :context

      def call
        target_group = group || shop&.group
        context.group = target_group
        context.monthly_revenue = calculate_revenue(target_group)
        context.shops_breakdown = target_group ? target_group.shops_revenue_breakdown(reference_year, reference_month) : []
      end

      private

      def calculate_revenue(target_group)
        return 0.to_d unless target_group

        start_date = Date.new(reference_year, reference_month, 1).beginning_of_day
        end_date = start_date.end_of_month.end_of_day

        # Receita consolidada de TODAS as lojas do grupo no período (faixa única do grupo).
        # Entregue conta como faturado mesmo sem a baixa do pagamento (Order::REPORT_AT_SQL); cancelado nunca conta.
        billed = target_group.orders
                             .reported_between(start_date, end_date)
                             .where.not(status: :cancelled)
                             .sum(:total_price)

        awaiting_pix = target_group.orders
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
