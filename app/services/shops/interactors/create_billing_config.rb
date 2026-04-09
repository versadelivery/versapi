module Shops
  module Interactors
    class CreateBillingConfig
      include Interactor

      delegate :shop, :billing_config_params, to: :context

      def call
        ShopBillingConfig.create!(
          shop: shop,
          document: billing_config_params[:document],
          billing_email: billing_config_params[:billing_email],
          billing_active: true
        )
      rescue StandardError => e
        context.fail!(error: e.message)
      end
    end
  end
end
