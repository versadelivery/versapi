module Orders
  module Interactors
    class AddItems
      include Interactor
      include SentryCapturable

      delegate :order, :params, to: :context

      def call
        return unless params[:new_items].present?

        ActiveRecord::Base.transaction do
          params[:new_items].each do |item_data|
            result = OrderItems::Organizers::Create.call(
              order: order,
              item: item_data.deep_symbolize_keys,
              shop: order.shop
            )

            unless result.success?
              context.fail!(message: "Erro ao adicionar item: #{result.error || result.message}")
            end
          end

          recalculate_order_total
        end
      rescue Interactor::Failure
        raise
      rescue => e
        context.fail!(message: "Erro ao adicionar itens: #{e.message}")
      end

      private

      def recalculate_order_total
        order.reload
        previous_items_total = order.total_items_price
        total_items_price = order.order_items.sum(:total_price)
        delivery_fee = Orders::DeliveryFeeRescaler.call(order: order, new_items_total: total_items_price)
        discount = Orders::DiscountRescaler.call(
          order: order, previous_items_total: previous_items_total, new_items_total: total_items_price
        )
        payment_adjustment = order.payment_adjustment_amount || 0
        pickup_adjustment = Orders::PickupAdjustmentRescaler.call(
          order: order, previous_items_total: previous_items_total, new_items_total: total_items_price
        )
        manual_adjustment = order.manual_adjustment || 0
        new_total = [ total_items_price + delivery_fee - discount + payment_adjustment + pickup_adjustment + manual_adjustment, 0 ].max

        order.update!(
          total_items_price: total_items_price,
          delivery_fee: delivery_fee,
          discount_amount: discount,
          pickup_adjustment_amount: pickup_adjustment,
          total_price: new_total
        )
      end
    end
  end
end
