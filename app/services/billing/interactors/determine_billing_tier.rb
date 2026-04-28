module Billing
  module Interactors
    class DetermineBillingTier
      include Interactor
      include SentryCapturable

      delegate :monthly_revenue, to: :context

      def call
        tier_info = MonthlyCharge.calculate_tier_and_amount(monthly_revenue)
        context.billing_tier = tier_info[:tier]
        context.charge_amount = tier_info[:amount]
      end
    end
  end
end
