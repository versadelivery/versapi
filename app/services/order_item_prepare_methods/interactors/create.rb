module OrderItemPrepareMethods
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :order_item, :catalog_item_prepare_method, to: :context

      def call
        context.order_item_prepare_method = create_order_item_prepare_method
      end

      private

      def create_order_item_prepare_method
        OrderItemPrepareMethod.create!(
          order_item: order_item,
          catalog_item_prepare_method: catalog_item_prepare_method,
          name: catalog_item_prepare_method.name
        )
      end
    end
  end
end
