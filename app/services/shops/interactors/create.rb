module Shops
  module Interactors
    class Create
      include Interactor

      delegate :shop_params, to: :context

      def call
        context.shop = create_shop
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def create_shop
        Shop.create!(shop_params)
      end
    end
  end
end
