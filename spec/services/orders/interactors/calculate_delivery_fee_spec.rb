require "rails_helper"

RSpec.describe Orders::Interactors::CalculateDeliveryFee do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop, total_items_price: 50.0, withdrawal: false) }

  # Order#broadcast_update hits a pre-existing bug unrelated to this interactor
  # (OrderItem#order_item_complements references a missing OrderItemComplement model,
  # which only surfaces when ActionCable's debug-level broadcast logging inspects the
  # payload). Stub it out here so these specs test delivery fee calculation only.
  before { allow(ActionCable.server).to receive(:broadcast) }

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

    context "when delivery_fee_kind is per_km" do
      let(:delivery_config) do
        shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0, max_delivery_distance_km: 10.0)
      end
      let(:address) { OrderAddress.create!(order: order, address: "Rua X, 1", latitude: -23.56, longitude: -46.64) }

      before do
        shop.update!(latitude: -23.5505, longitude: -46.6333)
        delivery_config
      end

      subject(:service) { described_class.call(order: order, shop: shop, address: address) }

      context "when the calculator says the order is deliverable" do
        before do
          allow(DeliveryFee::Calculators::ByDistance).to receive(:call).and_return(
            { distance_km: 3.2, fee: 11.4, deliverable: true }
          )
        end

        it "sets delivery_fee to the calculated fee" do
          service
          expect(order.reload.delivery_fee).to eq(11.4)
        end

        it "persists the computed distance on the address" do
          service
          expect(address.reload.distance_km).to eq(3.2)
        end
      end

      context "when the calculator says the address is out of range" do
        before do
          allow(DeliveryFee::Calculators::ByDistance).to receive(:call).and_return(
            { distance_km: 15.0, fee: 35.0, deliverable: false }
          )
        end

        it "fails with an out-of-range error" do
          expect(service.success?).to be false
          expect(service.error).to include("fora da área de entrega")
        end

        it "does not update the order's delivery_fee" do
          expect { service }.not_to change { order.reload.delivery_fee }
        end
      end
    end
  end
end
