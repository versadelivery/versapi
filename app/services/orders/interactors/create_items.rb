module Orders
  module Interactors
    class CreateItems
      include Interactor
      include SentryCapturable

      delegate :order, :params, :shop, to: :context

      def call
        context.items = create_items
      end

      private

      def create_items
        params[:items].map do |item|
          result = OrderItems::Organizers::Create.call(
            order: order,
            item: item,
            shop: shop
          )

          if result.success?
            result.order_item
          else
            context.fail!(error: result.error)
          end
        end
      end
    end
  end
end
