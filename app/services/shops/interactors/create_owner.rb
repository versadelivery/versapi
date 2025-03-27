module Shops
  module Interactors
    class CreateOwner
      include Interactor

      delegate :shop, :user_params, to: :context

      def call
        context.user = create_shop_user
      rescue StandardError => e
        context.fail!(error: e.message)
      end

      private

      def create_shop_user
        User.create!(user_params.merge(shop: shop, role: :owner))
      end
    end
  end
end
