require "rails_helper"

RSpec.describe Orders::Interactors::CreateAddress do
  let(:shop) { create(:shop) }
  let(:delivery_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :fixed, amount: 5.0) }

  describe "#call" do
    context "when order is withdrawal (pickup)" do
      let(:order) { create(:order, shop: shop, withdrawal: true) }

      subject(:service) do
        described_class.call(
          order: order,
          shop: shop,
          params: { address: { address: "Rua A", neighborhood: "Centro" } }
        )
      end

      before { delivery_config }

      it "succeeds without creating an address" do
        expect(service.success?).to be true
        expect(OrderAddress.where(order: order).count).to eq(0)
      end
    end

    context "when delivery_fee is NOT by neighborhood" do
      let(:order) { create(:order, shop: shop, withdrawal: false) }

      before { delivery_config }

      subject(:service) do
        described_class.call(
          order: order,
          shop: shop,
          params: { address: { address: "Rua B", neighborhood: "Bairro X", complement: "Apt 10", reference: "Perto do mercado" } }
        )
      end

      it "creates an order address" do
        expect(service.success?).to be true
        expect(service.address).to be_a(OrderAddress)
        expect(service.address.address).to eq("Rua B")
        expect(service.address.neighborhood).to eq("Bairro X")
        expect(service.address.complement).to eq("Apt 10")
        expect(service.address.reference).to eq("Perto do mercado")
      end

      it "does not set shop_delivery_neighborhood_id" do
        service
        expect(service.address.shop_delivery_neighborhood_id).to be_nil
      end
    end

    context "when delivery_fee is by neighborhood" do
      let(:per_neighborhood_config) { shop.create_shop_delivery_config!(delivery_fee_kind: :per_neighborhood, amount: 8.0) }
      let(:neighborhood) { per_neighborhood_config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 8.0) }
      let(:order) { create(:order, shop: shop, withdrawal: false) }

      before { neighborhood }

      context "when shop_delivery_neighborhood_id is provided" do
        subject(:service) do
          described_class.call(
            order: order,
            shop: shop,
            params: { address: { address: "Rua C", shop_delivery_neighborhood_id: neighborhood.id } }
          )
        end

        it "creates an address linked to the neighborhood" do
          expect(service.success?).to be true
          expect(service.address.shop_delivery_neighborhood_id).to eq(neighborhood.id)
          expect(service.address.neighborhood).to be_nil
        end
      end

      context "when shop_delivery_neighborhood_id is NOT provided" do
        subject(:service) do
          described_class.call(
            order: order,
            shop: shop,
            params: { address: { address: "Rua D", neighborhood: "Centro" } }
          )
        end

        it "fails with neighborhood not found error" do
          expect(service.success?).to be false
          expect(service.error).to include("not found")
        end
      end
    end
  end
end
