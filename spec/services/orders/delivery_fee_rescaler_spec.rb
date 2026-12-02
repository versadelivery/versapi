require "rails_helper"

RSpec.describe Orders::DeliveryFeeRescaler do
  let(:shop) { create(:shop) }
  let(:group) { create(:catalog_group, shop: shop) }

  describe ".call" do
    context "when delivery_fee_kind is per_neighborhood" do
      let!(:config) { shop.create_shop_delivery_config!(delivery_fee_kind: :per_neighborhood, amount: 5.0) }
      let!(:centro) { config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 3.0, min_value_free_delivery: 50.0) }
      let!(:pizza) do
        create(
          :catalog_item,
          catalog_group: group,
          name: "Pizza Calabresa",
          price: 40.0,
          free_delivery_enabled: true,
          free_delivery_scope: :selected_neighborhoods,
          free_delivery_neighborhood_ids: [ centro.id ]
        )
      end
      let!(:salgado) { create(:catalog_item, catalog_group: group, name: "Salgado", price: 10.0) }
      let(:order) { create(:order, shop: shop, delivery_fee: 3.0, total_items_price: 20.0, withdrawal: false) }

      before do
        create(:order_address, order: order, shop_delivery_neighborhood: centro)
      end

      it "zeroes delivery_fee when a qualifying free-delivery item is added" do
        create(:order_item, order: order, catalog_item: salgado, total_price: 10.0)
        create(:order_item, order: order, catalog_item: pizza, total_price: 40.0)

        expect(described_class.call(order: order, new_items_total: 45.0)).to eq(0.to_d)
      end

      it "restores neighborhood fee when qualifying item is removed and total is below threshold" do
        order.update!(delivery_fee: 0)
        create(:order_item, order: order, catalog_item: salgado, total_price: 10.0)

        expect(described_class.call(order: order, new_items_total: 10.0)).to eq(3.to_d)
      end

      it "keeps delivery_fee at 0 without double discount when both item and threshold qualify" do
        create(:order_item, order: order, catalog_item: pizza, total_price: 60.0)

        expect(described_class.call(order: order, new_items_total: 60.0)).to eq(0.to_d)
      end

      it "keeps current fee on withdrawal orders" do
        order.update!(withdrawal: true, delivery_fee: 0)
        expect(described_class.call(order: order, new_items_total: 10.0)).to eq(0.to_d)
      end
    end

    context "when delivery_fee_kind is per_km" do
      let!(:config) { create(:shop_delivery_config, :per_km, shop: shop, min_value_free_delivery: 80.0) }
      let!(:pizza) do
        create(
          :catalog_item,
          catalog_group: group,
          name: "Pizza KM",
          price: 45.0,
          free_delivery_enabled: true,
          free_delivery_scope: :max_distance,
          free_delivery_max_distance_km: 5.0
        )
      end
      let!(:refri) { create(:catalog_item, catalog_group: group, name: "Refri", price: 10.0) }
      let(:order) { create(:order, shop: shop, delivery_fee: 8.0, total_items_price: 10.0, withdrawal: false) }

      before do
        create(:order_address, :geolocated, order: order, distance_km: 4.5, duration_minutes: 10)
      end

      it "zeroes delivery_fee when adding a qualifying per_km item" do
        create(:order_item, order: order, catalog_item: pizza, total_price: 45.0)
        expect(described_class.call(order: order, new_items_total: 45.0)).to eq(0.to_d)
      end

      it "restores tier fee when only non-qualifying items remain below threshold" do
        order.update!(delivery_fee: 0)
        create(:order_item, order: order, catalog_item: refri, total_price: 10.0)
        expect(described_class.call(order: order, new_items_total: 10.0)).to eq(8.to_d)
      end
    end

    context "when delivery_fee_kind is fixed" do
      let!(:config) { shop.create_shop_delivery_config!(delivery_fee_kind: :fixed, amount: 7.0) }
      let!(:promo) { create(:catalog_item, catalog_group: group, free_delivery_enabled: true, free_delivery_scope: :all_areas) }
      let(:order) { create(:order, shop: shop, delivery_fee: 7.0, total_items_price: 20.0, withdrawal: false) }

      it "zeroes delivery_fee when a qualifying item is present" do
        create(:order_item, order: order, catalog_item: promo, total_price: 20.0)
        expect(described_class.call(order: order, new_items_total: 20.0)).to eq(0.to_d)
      end
    end
  end
end
