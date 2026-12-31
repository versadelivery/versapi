module Commissions
  module Interactors
    class ReverseForCharge
      include Interactor
      include SentryCapturable

      delegate :monthly_charge, to: :context

      def call
        commission = monthly_charge.commission
        return if commission.nil?

        # with_lock relê a linha travada: um repasse pode ter pago a comissão depois da primeira leitura
        commission.with_lock { commission.reverse! unless commission.paid? }
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
