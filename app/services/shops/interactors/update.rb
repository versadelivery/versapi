module Shops
  module Interactors
    class Update
      include Interactor

      delegate :params, :shop, to: :context

      def call
        context.shop = update_shop
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def update_shop
        shop.update!(params)
        shop.reload
      end
    end
  end
end
