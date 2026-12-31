module Billing
  module Interactors
    class BlockDelinquentShop
      include Interactor
      include SentryCapturable

      delegate :group, :shop, :monthly_charge, to: :context

      def call
        target_group = group || shop&.group || monthly_charge&.group
        return unless target_group

        target_group.mark_delinquent!

        Rails.logger.info("[Billing] Grupo #{target_group.id} marcado como inadimplente para cobrança #{monthly_charge&.id}")
      end
    end
  end
end
