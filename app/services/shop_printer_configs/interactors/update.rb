module ShopPrinterConfigs
  module Interactors
    class Update
      include Interactor
      include SentryCapturable

      delegate :params, :shop, to: :context

      def call
        config = shop.shop_printer_config || shop.build_shop_printer_config
        config.update!(params)
        context.shop_printer_config = config.reload
      rescue ActiveRecord::RecordInvalid => e
        capture_and_fail!(e)
      end
    end
  end
end
