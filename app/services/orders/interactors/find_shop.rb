module Orders
  module Interactors
    class FindShop
      include Interactor

      delegate :params, to: :context

      def call
        context.shop = find_shop
      end

      private

      def find_shop
        Shop.find(params[:shop_id])
      end
    end
  end
end
