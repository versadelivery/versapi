module Commissions
  module Interactors
    class ValidatePayoutRequest
      include Interactor
      include SentryCapturable

      delegate :group, :shop, :commission_ids, to: :context

      def call
        target_group = group || shop&.group
        context.group = target_group
        # FOR UPDATE: um segundo pedido simultâneo espera, relê e não acha nada disponível.
        commissions = fetch_commissions(target_group).order(:id).lock.to_a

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

      def fetch_commissions(target_group)
        return Commission.none unless target_group

        scope = target_group.earned_commissions.available
        commission_ids.nil? ? scope : scope.where(id: commission_ids)
      end
    end
  end
end
