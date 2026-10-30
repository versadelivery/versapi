module OrderItems
  module Interactors
    class Create
      include Interactor
      include SentryCapturable

      delegate :order, :item, :catalog_item, to: :context

      def call
        context.order_item = create_order_item
      end

      private

      def create_order_item
        OrderItem.create!(
          order: order,
          catalog_item: catalog_item,
          name: catalog_item.name,
          price: catalog_item.price,
          price_with_discount: catalog_item.price_with_discount,
          quantity: item[:quantity],
          weight: item[:weight],
          weight_confirmed: ActiveModel::Type::Boolean.new.cast(item[:weight_confirmed]) || false,
          observation: item[:observation],
          item_type: catalog_item.item_type
        )
      end
    end
  end
end
