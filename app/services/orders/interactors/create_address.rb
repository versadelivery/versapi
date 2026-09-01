module Orders
  module Interactors
    class CreateAddress
      include Interactor
      include SentryCapturable

      delegate :order, :shop, :params, to: :context

      GEOCODE_ERROR = "Não foi possível localizar esse endereço. Verifique e tente novamente.".freeze
      TOO_SHORT_ERROR = "Informe um endereço mais completo (rua e número).".freeze
      MIN_ADDRESS_LENGTH = 8

      def call
        return if withdrawal?
        return context.fail!(error: "Shop delivery neighborhood not found") if verify_condition_in_delivery_neighborhood
        return context.fail!(error: TOO_SHORT_ERROR) if delivery_fee_by_distance? && address_too_short?
        return context.fail!(error: GEOCODE_ERROR) if delivery_fee_by_distance? && resolved_coordinates.nil?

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
          reference: address[:reference],
          latitude: resolved_coordinates&.dig(:latitude),
          longitude: resolved_coordinates&.dig(:longitude)
        )
      end

      # Prefer coordinates the customer already confirmed on the map (sent directly from the
      # front, matching what was shown/quoted) over re-geocoding the free-text address — avoids
      # drift between what was quoted and what actually gets charged. Falls back to geocoding
      # the text server-side for clients that don't send coordinates (e.g. a future mobile app).
      def resolved_coordinates
        return nil unless delivery_fee_by_distance?
        @resolved_coordinates ||= confirmed_coordinates || Geocoding::Client.new.geocode(address[:address], near: shop_coordinates)
      end

      def confirmed_coordinates
        return nil if address[:latitude].blank? || address[:longitude].blank?
        { latitude: address[:latitude].to_f, longitude: address[:longitude].to_f }
      end

      # Only guards the geocode-fallback path — if the customer already confirmed a pin on the
      # map, the address text's length doesn't matter (a real location was already picked).
      def address_too_short?
        return false if confirmed_coordinates
        address[:address].to_s.strip.length < MIN_ADDRESS_LENGTH
      end

      def shop_coordinates
        return nil if shop.latitude.blank? || shop.longitude.blank?
        { latitude: shop.latitude, longitude: shop.longitude }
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

      def delivery_fee_by_distance?
        shop.shop_delivery_config.delivery_fee_by_distance?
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
