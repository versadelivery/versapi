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
  end
end
