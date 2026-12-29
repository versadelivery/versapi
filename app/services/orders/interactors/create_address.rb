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
          number: address[:number],
          neighborhood: delivery_fee_by_neighborhood? ? nil : address[:neighborhood],
          shop_delivery_neighborhood_id: delivery_fee_by_neighborhood? ? shop_delivery_neighborhood.id : nil,
          complement: address[:complement],
          reference: address[:reference],
          latitude: latitude,
          longitude: longitude,
          store_latitude: store_coordinates&.first,
          store_longitude: store_coordinates&.last,
          delivery_fee_kind: shop_delivery_config.delivery_fee_kind
        )
      end

      def address
        params[:address]
      end

      def latitude
        coordinates&.first
      end

      def longitude
        coordinates&.last
      end

      # Por km o ponto inválido já foi recusado em ValidateDeliveryArea; nas outras lojas ele só não é gravado
      def coordinates
        @coordinates ||= Geo::Coordinates.parse(address[:latitude], address[:longitude])
      end

      def store_coordinates
        return nil unless delivery_fee_by_km?

        shop_delivery_config.coordinates
      end

      def withdrawal?
        order.withdrawal
      end

      def shop_delivery_config
        @shop_delivery_config ||= shop.shop_delivery_config
      end

      def delivery_fee_by_neighborhood?
        shop_delivery_config.delivery_fee_by_neighborhood?
      end

      def delivery_fee_by_km?
        shop_delivery_config.delivery_fee_by_km?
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
        @shop_delivery_neighborhood ||= ShopDeliveryNeighborhood.find_by(id: address[:shop_delivery_neighborhood_id], shop_delivery_config_id: shop_delivery_config.id)
      end
    end
  end
end
