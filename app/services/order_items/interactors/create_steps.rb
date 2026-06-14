module OrderItems
  module Interactors
    class CreateSteps
      include Interactor
      include SentryCapturable

      delegate :order_item, :item, :catalog_item, to: :context

      def call
        context.order_item_steps = create_order_item_steps if item[:steps].present?
      end

      private

      def create_order_item_steps
        item[:steps].map do |step|
          OrderItemSteps::Organizers::Create.call(
            order_item: order_item,
            step: step,
            catalog_item: catalog_item
          )
        end
      end
    end
  end
end
