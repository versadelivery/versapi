module Billing
  module Interactors
    class UnblockShop
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        shop.clear_delinquency!

        Rails.logger.info("[Billing] Inadimplencia da shop #{shop.id} removida")
      end
    end
  end
end
