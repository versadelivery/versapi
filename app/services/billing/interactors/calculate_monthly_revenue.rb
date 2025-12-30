module Billing
  module Interactors
    class CalculateMonthlyRevenue
      include Interactor

      delegate :shop, :reference_year, :reference_month, to: :context

      def call
        context.monthly_revenue = calculate_revenue
      end

      private

      def calculate_revenue
        start_date = Date.new(reference_year, reference_month, 1).beginning_of_day
        end_date = start_date.end_of_month.end_of_day

        shop.orders
            .where(paid_at: start_date..end_date)
            .where.not(status: :cancelled)
            .sum(:total_price) || BigDecimal("0")
      end
    end
  end
end
