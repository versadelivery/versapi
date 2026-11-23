module OrderItems
  module Interactors
    class CalculateTotal
      include Interactor
      include SentryCapturable

      delegate :order_item, to: :context

      def call
        update_order_item_total
      end

      private

      def update_order_item_total
        order_item.update!(total_price: calculate_total)
      end

      def calculate_total
        if weight_based?
          quantity = order_item.quantity || 1
          # Peso da etiqueta já é o de todas as unidades: não multiplica de novo pela quantidade
          return order_price * (order_item.weight || 1) + (extras_price + complements_price + steps_price) * quantity if order_item.weight_total?

          (order_price * (order_item.weight || 1) + extras_price + complements_price + steps_price) * quantity
        else
          (order_price + extras_price + complements_price + steps_price) * order_item.quantity
        end
      end

      def weight_based?
        order_item.weight_per_kg? || order_item.weight_per_g?
      end

      def order_price
        order_item.price_with_discount ? order_item.price_with_discount : order_item.price
      end

      def complements_price
        order_item.order_item_complements.joins(:catalog_complement_option).sum("catalog_complement_options.price")
      end

      def extras_price
        order_item.order_item_extras.sum(:price)
      end

      def steps_price
        prices = order_item.order_item_steps.pluck(:price).map(&:to_d)
        return 0.to_d if prices.empty?

        if order_item.catalog_item&.assembly_pricing_mode == "highest"
          prices.max * prices.length
        else
          prices.sum
        end
      end
    end
  end
end
