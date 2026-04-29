module Billing
  module Interactors
    class BlockDelinquentShop
      include Interactor
      include SentryCapturable

      delegate :shop, :monthly_charge, to: :context

      def call
        shop.mark_delinquent!

        Rails.logger.info("[Billing] Shop #{shop.id} marcada como inadimplente para cobrança #{monthly_charge.id}")
      end
    end
  end
end
