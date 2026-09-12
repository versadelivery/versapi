module Shops
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :shop_params, to: :context

      def call
        context.shop = create_shop
      rescue ActiveRecord::RecordInvalid => e
        context.fail!(error: e.record.errors.full_messages.join(", "))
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
