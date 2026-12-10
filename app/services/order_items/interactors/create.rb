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

      # Só uma linha de item por peso, com peso informado, pode ser marcada como conferida
      def weight_confirmed?
        catalog_item.item_type != "unit" && item[:weight].present? &&
          ActiveModel::Type::Boolean.new.cast(item[:weight_confirmed]) || false
      end

      def create_order_item
        OrderItem.create!(
          order: order,
          catalog_item: catalog_item,
          name: catalog_item.name,
          print_name: catalog_item.print_name.presence,
          price: catalog_item.price,
          price_with_discount: catalog_item.price_with_discount,
          quantity: item[:quantity],
          weight: item[:weight],
          requested_weight: item[:weight],
          weight_confirmed: weight_confirmed?,
          weight_total: weight_confirmed?,
          requested_weight_total: weight_confirmed?,
          observation: item[:observation],
          item_type: catalog_item.item_type
        )
      end
    end
  end
end
