module DeliveryFees
  # Fonte única para decidir se algum item do pedido concede frete grátis no destino escolhido.
  class ItemFreeDeliveryEvaluator
    Result = Data.define(:qualified, :qualifying_item) do
      def qualified?
        qualified
      end
    end

    def self.call(catalog_items:, shop_delivery_config:, neighborhood_id: nil, distance_km: nil)
      new(
        catalog_items: catalog_items,
        shop_delivery_config: shop_delivery_config,
        neighborhood_id: neighborhood_id,
        distance_km: distance_km
      ).call
    end

    def initialize(catalog_items:, shop_delivery_config:, neighborhood_id: nil, distance_km: nil)
      @catalog_items = Array(catalog_items).compact
      @config = shop_delivery_config
      @neighborhood_id = neighborhood_id.presence&.to_i
      @distance_km = distance_km.present? ? distance_km.to_d : nil
    end

    def call
      return Result.new(qualified: false, qualifying_item: nil) if @config.blank? || @config.to_be_agreed?

      qualifying_item = @catalog_items.find { |item| item_qualifies?(item) }
      Result.new(qualified: qualifying_item.present?, qualifying_item: qualifying_item)
    end

    private

    def item_qualifies?(item)
      return false unless item.free_delivery_enabled?

      case @config.delivery_fee_kind
      when "fixed"
        item.free_delivery_all_areas?
      when "per_neighborhood"
        qualifies_per_neighborhood?(item)
      when "per_km"
        qualifies_per_km?(item)
      else
        false
      end
    end

    def qualifies_per_neighborhood?(item)
      return true if item.free_delivery_all_areas?
      return false unless item.free_delivery_selected_neighborhoods?
      return false if @neighborhood_id.blank?

      item.free_delivery_neighborhoods.map(&:id).include?(@neighborhood_id)
    end

    def qualifies_per_km?(item)
      return true if item.free_delivery_all_areas?
      return false unless item.free_delivery_max_distance?
      return false if @distance_km.blank? || item.free_delivery_max_distance_km.blank?

      @distance_km <= item.free_delivery_max_distance_km.to_d
    end
  end
end
