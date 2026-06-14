module OrderItems
  module Interactors
    class CreatePrepareMethods
      include Interactor
      include SentryCapturable

      delegate :order_item, :item, :catalog_item, to: :context

      def call
        context.order_item_prepare_methods = create_order_item_prepare_methods if item[:prepare_methods_ids].present?
      end

      private

      def create_order_item_prepare_methods
        item[:prepare_methods_ids].map do |prepare_method|
          result = OrderItemPrepareMethods::Organizers::Create.call(
            order_item: order_item,
            prepare_method_id: prepare_method,
            catalog_item_id: catalog_item.id
          )

          if result.success?
            result.order_item_prepare_method
          else
            context.fail!(error: result.error)
          end
        end
      end
    end
  end
end
