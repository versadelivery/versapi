module Billing
  module Interactors
    class UnblockShop
      include Interactor
      include SentryCapturable

      delegate :group, :shop, to: :context

      def call
        target_group = group || shop&.group
        return unless target_group

        target_group.clear_delinquency!

        Rails.logger.info("[Billing] Inadimplencia do grupo #{target_group.id} removida")
      end
    end
  end
end
