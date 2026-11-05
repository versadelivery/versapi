module Orders
  module Interactors
    class FindShop
      include Interactor
      include SentryCapturable

      delegate :params, to: :context

      def call
        # a loja já resolvida pelo controller (token do lojista) não pode ser trocada pelo body
        context.shop ||= find_shop
      end

      private

      def find_shop
        Shop.find(params[:shop_id])
      end
    end
  end
end
