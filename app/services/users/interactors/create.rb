module Users
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :params, :shop_id, to: :context

      def call
        context.user = create_user
      rescue StandardError => e
        capture_and_fail!(e)
      end

      private

      def create_user
        User.create!(params.merge(shop_id: shop_id))
      end
    end
  end
end
