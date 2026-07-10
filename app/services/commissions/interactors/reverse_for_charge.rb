module Commissions
  module Interactors
    class ReverseForCharge
      include Interactor
      include SentryCapturable

      delegate :monthly_charge, to: :context

      def call
        commission = monthly_charge.commission
        return if commission.nil?
        return if commission.paid?

        commission.reverse!
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
