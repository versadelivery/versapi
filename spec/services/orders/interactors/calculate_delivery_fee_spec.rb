require "rails_helper"

RSpec.describe Orders::Interactors::CalculateDeliveryFee do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop, total_items_price: 50.0, withdrawal: false) }

  describe "#call" do
    context "when order is withdrawal (pickup)" do
      let(:order) { create(:order, shop: shop, withdrawal: true) }
      let(:delivery_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :fixed, amount: 10.0) }
      let(:address) { double(:address) }

      subject(:service) { described_class.call(order: order, shop: shop, address: address) }

      before { delivery_config }

      it "sets delivery_fee to 0" do
        service
        expect(order.reload.delivery_fee).to eq(0)
      end
    end

    context "when delivery_fee_kind is fixed" do
      let(:delivery_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :fixed, amount: 7.5) }
      let(:address) { double(:address) }

      subject(:service) { described_class.call(order: order, shop: shop, address: address) }

      before { delivery_config }

      it "sets delivery_fee to the fixed amount" do
        service
        expect(order.reload.delivery_fee).to eq(7.5)
      end
    end

    context "when delivery_fee_kind is fixed with min_value_free_delivery" do
      let(:delivery_config) do
        shop.create_shop_delivery_config!(delivery_fee_kind: :fixed, amount: 7.5, min_value_free_delivery: 40.0)
      end
      let(:address) { double(:address) }

      subject(:service) { described_class.call(order: order, shop: shop, address: address) }

      before { delivery_config }

      it "makes delivery free when items reach the threshold" do
        service
        expect(order.reload.delivery_fee).to eq(0)
      end

      it "charges the fixed amount below the threshold" do
        order.update!(total_items_price: 30.0)
        service
        expect(order.reload.delivery_fee).to eq(7.5)
      end
    end

    context "when delivery_fee_kind is to_be_agreed" do
      let(:delivery_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :to_be_agreed) }
      let(:address) { double(:address) }

      subject(:service) { described_class.call(order: order, shop: shop, address: address) }

      before { delivery_config }

      it "sets delivery_fee to nil" do
        service
        expect(order.reload.delivery_fee).to be_nil
      end
    end

    context "when delivery_fee_kind is per_neighborhood" do
      let(:delivery_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :per_neighborhood, amount: 5.0) }

      context "when neighborhood has no min_value_free_delivery" do
        let(:neighborhood) do
          delivery_config.shop_delivery_neighborhoods.create!(name: "Bairro A", amount: 6.0)
        end
        let(:address) { double(:address, shop_delivery_neighborhood: neighborhood) }

        subject(:service) { described_class.call(order: order, shop: shop, address: address) }

        it "sets delivery_fee to the neighborhood amount" do
          service
          expect(order.reload.delivery_fee).to eq(6.0)
        end
      end

      context "when neighborhood has min_value_free_delivery and order meets threshold" do
        let(:neighborhood) do
          delivery_config.shop_delivery_neighborhoods.create!(
            name: "Bairro B",
            amount: 5.0,
            min_value_free_delivery: 40.0
          )
        end
        let(:address) { double(:address, shop_delivery_neighborhood: neighborhood) }
        let(:order) { create(:order, shop: shop, total_items_price: 50.0, withdrawal: false) }

        subject(:service) { described_class.call(order: order, shop: shop, address: address) }

        it "sets delivery_fee to 0 (free delivery)" do
          service
          expect(order.reload.delivery_fee).to eq(0)
        end
      end

      context "when neighborhood has min_value_free_delivery but order is below threshold" do
        let(:neighborhood) do
          delivery_config.shop_delivery_neighborhoods.create!(
            name: "Bairro C",
            amount: 5.0,
            min_value_free_delivery: 100.0
          )
        end
        let(:address) { double(:address, shop_delivery_neighborhood: neighborhood) }
        let(:order) { create(:order, shop: shop, total_items_price: 50.0, withdrawal: false) }

        subject(:service) { described_class.call(order: order, shop: shop, address: address) }

        it "sets delivery_fee to the neighborhood amount" do
          service
          expect(order.reload.delivery_fee).to eq(5.0)
        end
      end
    end

    context "when delivery_fee_kind is per_km" do
      let!(:delivery_config) { create(:shop_delivery_config, :per_km, shop: shop) }
      let(:address) { create(:order_address, :geolocated, order: order, distance_km: nil, duration_minutes: nil) }
      let(:km_delivery) { { distance_km: 4.7, duration_minutes: 12, tier_amount: 8.0 } }

      subject(:service) do
        described_class.call(order: order, shop: shop, address: address, km_delivery: km_delivery)
      end

      before { shop.reload }

      it "sets delivery_fee from the tier resolved during validation" do
        service
        expect(order.reload.delivery_fee).to eq(8.0)
      end

      it "persists the routed distance on the order address" do
        service
        expect(address.reload.distance_km).to eq(4.7)
        expect(address.reload.duration_minutes).to eq(12)
      end

      context "when the order reaches the free delivery threshold" do
        let(:km_delivery) { { distance_km: 4.7, duration_minutes: 12, tier_amount: 8.0, free_delivery_minimum: 40.to_d } }

        it "zeroes the fee" do
          service
          expect(order.reload.delivery_fee).to eq(0)
        end
      end

      context "when the route was not resolved" do
        let(:km_delivery) { nil }

        it "leaves the fee undefined" do
          service
          expect(order.reload.delivery_fee).to be_nil
        end
      end

      context "when an item grants free delivery within max_distance" do
        let(:group) { create(:catalog_group, shop: shop) }
        let(:pizza) do
          create(
            :catalog_item,
            catalog_group: group,
            name: "Pizza KM",
            free_delivery_enabled: true,
            free_delivery_scope: :max_distance,
            free_delivery_max_distance_km: 5.0
          )
        end

        before { create(:order_item, order: order, catalog_item: pizza) }

        it "persists distance_km and zeroes the fee" do
          service
          expect(address.reload.distance_km).to eq(4.7)
          expect(order.reload.delivery_fee).to eq(0)
        end
      end
    end

    context "when an item grants free delivery in per_neighborhood mode" do
      let(:delivery_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :per_neighborhood, amount: 5.0) }
      let(:centro) { delivery_config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 3.0, min_value_free_delivery: 50.0) }
      let(:barra) { delivery_config.shop_delivery_neighborhoods.create!(name: "Barra", amount: 6.0) }
      let(:group) { create(:catalog_group, shop: shop) }
      let(:pizza) do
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
      let(:refri) { create(:catalog_item, catalog_group: group, name: "Refrigerante 2L", price: 10.0) }
      let(:salgado) { create(:catalog_item, catalog_group: group, name: "Salgado", price: 5.0) }

      it "makes the entire mixed order free in a qualifying neighborhood even below threshold" do
        order.update!(total_items_price: 45.0)
        create(:order_item, order: order, catalog_item: pizza)
        create(:order_item, order: order, catalog_item: refri)
        create(:order_item, order: order, catalog_item: salgado)
        address = double(:address, shop_delivery_neighborhood: centro)

        described_class.call(order: order, shop: shop, address: address)
        expect(order.reload.delivery_fee).to eq(0)
      end

      it "charges the neighborhood fee when destination neighborhood is not selected" do
        order.update!(total_items_price: 45.0)
        create(:order_item, order: order, catalog_item: pizza)
        address = double(:address, shop_delivery_neighborhood: barra)

        described_class.call(order: order, shop: shop, address: address)
        expect(order.reload.delivery_fee).to eq(6.0)
      end

      it "does not double-discount when both item free delivery and neighborhood threshold apply" do
        order.update!(total_items_price: 60.0)
        create(:order_item, order: order, catalog_item: pizza, total_price: 60.0)
        address = double(:address, shop_delivery_neighborhood: centro)

        described_class.call(order: order, shop: shop, address: address)
        Orders::Interactors::CalculateOrderTotal.call(order: order)

        order.reload
        expect(order.delivery_fee).to eq(0)
        expect(order.total_price).to eq(60.0)
      end
    end
  end
end
