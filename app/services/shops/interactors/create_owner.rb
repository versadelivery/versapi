module Shops
  module Interactors
    class CreateOwner
      include Interactor
      include SentryCapturable

      delegate :shop, :user_params, to: :context

      def call
        context.user = create_shop_user
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def create_shop_user
        User.create!(user_params.merge(shop: shop, role: :owner))
      end
    end
  end
end
