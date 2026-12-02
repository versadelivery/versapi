require "rails_helper"

RSpec.describe DeliveryFees::ItemFreeDeliveryEvaluator do
  let(:shop) { create(:shop) }
  let(:group) { create(:catalog_group, shop: shop) }

  describe ".call" do
    context "when shop_delivery_config is nil or to_be_agreed" do
      let(:config) { shop.create_shop_delivery_config!(delivery_fee_kind: :to_be_agreed) }
      let(:item) { create(:catalog_item, catalog_group: group, free_delivery_enabled: true, free_delivery_scope: :all_areas) }

      it "returns not qualified for to_be_agreed" do
        result = described_class.call(catalog_items: [ item ], shop_delivery_config: config)
        expect(result).not_to be_qualified
        expect(result.qualifying_item).to be_nil
      end

      it "returns not qualified for nil config" do
        result = described_class.call(catalog_items: [ item ], shop_delivery_config: nil)
        expect(result).not_to be_qualified
      end
    end

    context "when delivery_fee_kind is fixed" do
      let(:config) { shop.create_shop_delivery_config!(delivery_fee_kind: :fixed, amount: 8.0) }

      it "qualifies when any item has free delivery enabled for all_areas" do
        regular = create(:catalog_item, catalog_group: group, name: "Refrigerante")
        promo = create(:catalog_item, catalog_group: group, name: "Pizza", free_delivery_enabled: true, free_delivery_scope: :all_areas)

        result = described_class.call(catalog_items: [ regular, promo ], shop_delivery_config: config)
        expect(result).to be_qualified
        expect(result.qualifying_item).to eq(promo)
      end

      it "does not qualify when scope is incompatible with fixed mode" do
        item = create(:catalog_item, catalog_group: group, free_delivery_enabled: true, free_delivery_scope: :max_distance, free_delivery_max_distance_km: 5)

        result = described_class.call(catalog_items: [ item ], shop_delivery_config: config)
        expect(result).not_to be_qualified
      end
    end

    context "when delivery_fee_kind is per_neighborhood" do
      let(:config) { shop.create_shop_delivery_config!(delivery_fee_kind: :per_neighborhood, amount: 5.0) }
      let(:centro) { config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 3.0) }
      let(:barra) { config.shop_delivery_neighborhoods.create!(name: "Barra", amount: 6.0) }

      it "qualifies for all_areas in any neighborhood" do
        item = create(:catalog_item, catalog_group: group, free_delivery_enabled: true, free_delivery_scope: :all_areas)

        result = described_class.call(catalog_items: [ item ], shop_delivery_config: config, neighborhood_id: barra.id)
        expect(result).to be_qualified
      end

      it "qualifies for selected_neighborhoods only when neighborhood matches" do
        item = create(
          :catalog_item,
          catalog_group: group,
          name: "Pizza Calabresa",
          free_delivery_enabled: true,
          free_delivery_scope: :selected_neighborhoods,
          free_delivery_neighborhood_ids: [ centro.id ]
        )

        expect(described_class.call(catalog_items: [ item ], shop_delivery_config: config, neighborhood_id: centro.id)).to be_qualified
        expect(described_class.call(catalog_items: [ item ], shop_delivery_config: config, neighborhood_id: barra.id)).not_to be_qualified
        expect(described_class.call(catalog_items: [ item ], shop_delivery_config: config, neighborhood_id: nil)).not_to be_qualified
      end

      it "does not qualify if all selected neighborhoods were deleted" do
        item = create(
          :catalog_item,
          catalog_group: group,
          free_delivery_enabled: true,
          free_delivery_scope: :selected_neighborhoods,
          free_delivery_neighborhood_ids: [ centro.id ]
        )
        centro.destroy!
        item.reload

        expect(described_class.call(catalog_items: [ item ], shop_delivery_config: config, neighborhood_id: barra.id)).not_to be_qualified
      end
    end

    context "when delivery_fee_kind is per_km" do
      let(:config) { create(:shop_delivery_config, :per_km, shop: shop) }

      it "qualifies for all_areas at any distance" do
        item = create(:catalog_item, catalog_group: group, free_delivery_enabled: true, free_delivery_scope: :all_areas)

        expect(described_class.call(catalog_items: [ item ], shop_delivery_config: config, distance_km: 8.5)).to be_qualified
      end

      it "qualifies for max_distance up to and including the limit" do
        item = create(
          :catalog_item,
          catalog_group: group,
          free_delivery_enabled: true,
          free_delivery_scope: :max_distance,
          free_delivery_max_distance_km: 5.0
        )

        expect(described_class.call(catalog_items: [ item ], shop_delivery_config: config, distance_km: 4.9)).to be_qualified
        expect(described_class.call(catalog_items: [ item ], shop_delivery_config: config, distance_km: 5.0)).to be_qualified
        expect(described_class.call(catalog_items: [ item ], shop_delivery_config: config, distance_km: 5.1)).not_to be_qualified
        expect(described_class.call(catalog_items: [ item ], shop_delivery_config: config, distance_km: nil)).not_to be_qualified
      end
    end
  end
end
