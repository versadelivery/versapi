module OrderItems
  module Interactors
    class CreateExtras
      include Interactor
      include SentryCapturable

      delegate :order_item, :item, :catalog_item, to: :context

      def call
        context.order_item_extras = create_order_item_extras if item[:extras_ids].present?
      end

      private

      def create_order_item_extras
        item[:extras_ids].map do |extra|
          result = OrderItemExtras::Organizers::Create.call(
            order_item: order_item,
            extra_id: extra,
            catalog_item_id: catalog_item.id
          )

          if result.success?
            result.order_item_extra
          else
            context.fail!(error: result.error)
          end
        end
      end
    end
  end
end
