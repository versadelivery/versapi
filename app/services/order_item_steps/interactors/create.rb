module OrderItemSteps
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :order_item, :catalog_item_step, :catalog_item_step_option, to: :context

      def call
        context.order_item_step = create_order_item_step
      end

      private

      def create_order_item_step
        OrderItemStep.create!(
          order_item: order_item,
          catalog_item_step: catalog_item_step,
          catalog_item_step_option: catalog_item_step_option,
          name: catalog_item_step.name,
          value: catalog_item_step_option.name,
          price: catalog_item_step_option.price,
          include_in_print: catalog_item_step.include_in_print
        )
      end
    end
  end
end
