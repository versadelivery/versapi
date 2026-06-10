module Billing
  module Interactors
    class CreateMonthlyCharge
      include Interactor
      include SentryCapturable

      delegate :shop, :reference_year, :reference_month,
               :monthly_revenue, :billing_tier, :charge_amount, to: :context

      def call
        existing = find_existing_charge

        if existing
          handle_existing_charge(existing)
          return
        end

        context.monthly_charge = create_charge
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end

      private

      def find_existing_charge
        MonthlyCharge.find_by(
          shop: shop,
          reference_year: reference_year,
          reference_month: reference_month
        )
      end

      def handle_existing_charge(existing)
        if existing.cancelled?
          existing.destroy
          context.monthly_charge = create_charge
        else
          context.monthly_charge = existing
          context.fail!(error: "Cobrança já existe para este período")
        end
      end

      def create_charge
        MonthlyCharge.create!(
          shop: shop,
          reference_year: reference_year,
          reference_month: reference_month,
          monthly_revenue: monthly_revenue,
          billing_tier: billing_tier,
          charge_amount: charge_amount,
          due_date: calculate_due_date,
          status: charge_amount.zero? ? :paid : :pending
        )
      end

      def calculate_due_date
        next_month = Date.new(reference_year, reference_month, 1) + 1.month
        Date.new(next_month.year, next_month.month, 7)
      end
    end
  end
end
