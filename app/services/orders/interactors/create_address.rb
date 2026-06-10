module Orders
  module Interactors
    class CreateAddress
      include Interactor
      include SentryCapturable

      delegate :order, :shop, :params, to: :context

      def call
        return if withdrawal?
        return context.fail!(error: "Shop delivery neighborhood not found") if verify_condition_in_delivery_neighborhood

        context.address = create_address
      end

      private

      def verify_condition_in_delivery_neighborhood
        return false if !delivery_fee_by_neighborhood?
        return false if address[:shop_delivery_neighborhood_id].present?
        true
      end

      def create_address
        OrderAddress.create!(
          order: order,
          address: address[:address],
          neighborhood: delivery_fee_by_neighborhood? ? nil : address[:neighborhood],
          shop_delivery_neighborhood_id: delivery_fee_by_neighborhood? ? shop_delivery_neighborhood.id : nil,
          complement: address[:complement],
          reference: address[:reference]
        )
      end

      def address
        params[:address]
      end

      def withdrawal?
        order.withdrawal
      end

      def delivery_fee_by_neighborhood?
        shop.shop_delivery_config.delivery_fee_by_neighborhood?
      end

      def shop_delivery_neighborhood
        result = find_shop_delivery_neighborhood

        if result.present?
          result
        else
          context.fail!(error: "Shop delivery neighborhood not found")
        end
      end

      def find_shop_delivery_neighborhood
        @shop_delivery_neighborhood ||= ShopDeliveryNeighborhood.find_by(id: address[:shop_delivery_neighborhood_id], shop_delivery_config_id: shop_delivery_config_id)
      end

      def shop_delivery_config_id
        shop.shop_delivery_config_id
      end
    end
  end
end
