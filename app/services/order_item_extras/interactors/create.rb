module OrderItemExtras
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :order_item, :catalog_item_extra, to: :context

      def call
        context.order_item_extra = create_order_item_extra
      rescue => e
        capture_and_fail!(e)
      end

      private

      def create_order_item_extra
        OrderItemExtra.create!(
          order_item: order_item,
          catalog_item_extra: catalog_item_extra,
          name: catalog_item_extra.name,
          price: catalog_item_extra.price
        )
      end
    end
  end
end
