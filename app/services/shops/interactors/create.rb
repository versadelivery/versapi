module Shops
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :shop_params, to: :context

      def call
        context.shop = create_shop
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def create_shop
        Shop.create!(shop_params)
      end
    end
  end
end
