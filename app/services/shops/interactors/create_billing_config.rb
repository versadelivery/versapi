module Shops
  module Interactors
    class CreateBillingConfig
      include Interactor
      include SentryCapturable

      delegate :shop, :billing_config_params, to: :context

      def call
        ShopBillingConfig.create!(
          group: shop.group,
          shop: shop,
          document: billing_config_params&.dig(:document),
          billing_email: billing_config_params&.dig(:billing_email),
          billing_active: true
        )
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
