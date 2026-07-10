module Commissions
  module Interactors
    class ValidatePayoutRequest
      include Interactor
      include SentryCapturable

      delegate :shop, :commission_ids, to: :context

      def call
        commissions = fetch_commissions

        if commissions.empty?
          context.fail!(error: "Nenhuma comissão disponível para repasse")
          return
        end

        context.commissions_to_pay = commissions
        context.total_amount = commissions.sum(:amount)
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def fetch_commissions
        scope = shop.earned_commissions.available
        commission_ids.present? ? scope.where(id: commission_ids) : scope
      end
    end
  end
end
