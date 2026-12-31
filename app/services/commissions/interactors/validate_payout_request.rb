module Commissions
  module Interactors
    class ValidatePayoutRequest
      include Interactor
      include SentryCapturable

      delegate :shop, :commission_ids, to: :context

      def call
        # FOR UPDATE: um segundo pedido simultâneo espera, relê e não acha nada disponível.
        commissions = fetch_commissions.order(:id).lock.to_a

        if commissions.empty?
          context.fail!(error: "Nenhuma comissão disponível para repasse")
          return
        end

        context.commissions_to_pay = commissions
        context.total_amount = commissions.sum(&:amount)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def fetch_commissions
        scope = shop.earned_commissions.available
        commission_ids.nil? ? scope : scope.where(id: commission_ids)
      end
    end
  end
end
