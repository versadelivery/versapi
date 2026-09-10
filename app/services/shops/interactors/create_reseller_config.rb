module Shops
  module Interactors
    class CreateResellerConfig
      include Interactor
      include SentryCapturable

      delegate :shop, to: :context

      def call
        ShopResellerConfig.create!(shop: shop)
      rescue StandardError => e
        capture_and_fail!(e)
      end
    end
  end
end
