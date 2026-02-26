module OrderItems
  module Interactors
    class CalculateTotal
      include Interactor

      delegate :order_item, :extras, to: :context

      def call
        update_order_item_total
      end

      private

      def update_order_item_total
        order_item.update(total_price: calculate_total)
      end

      def calculate_total
        (order_price + extras_price + complements_price) * order_item.quantity
      end

      def order_price
        order_item.price_with_discount ? order_item.price_with_discount : order_item.price
      end

      def extras_price
        return 0 if extras.blank?
        extras.sum(&:price)
      end

      def complements_price
        order_item.order_item_complements.joins(:catalog_complement_option).sum("catalog_complement_options.price")
      end
    end
  end
end
