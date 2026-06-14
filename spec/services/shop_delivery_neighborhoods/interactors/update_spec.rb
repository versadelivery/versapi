require "rails_helper"

RSpec.describe ShopDeliveryNeighborhoods::Interactors::Update do
  let(:shop) { create(:shop, approved: true) }
  let!(:shop_delivery_config) do
    ShopDeliveryConfig.create!(shop: shop, delivery_fee_kind: :per_neighborhood, amount: 5.0)
  end
  let!(:neighborhood) do
    ShopDeliveryNeighborhood.create!(shop_delivery_config: shop_delivery_config, name: "Centro", amount: 5.0)
  end

  describe "#call" do
    context "when params are valid" do
      let(:params) { { name: "Jardins", amount: 12.0 } }

      subject(:service) { described_class.call(shop_delivery_neighborhood: neighborhood, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "updates the neighborhood" do
        service
        neighborhood.reload
        expect(neighborhood.name).to eq("Jardins")
        expect(neighborhood.amount).to eq(12.0)
      end

      it "returns the updated neighborhood" do
        expect(service.shop_delivery_neighborhood).to eq(neighborhood)
        expect(service.shop_delivery_neighborhood.name).to eq("Jardins")
      end
    end

    context "when params are invalid (negative amount)" do
      let(:params) { { amount: -5.0 } }

      subject(:service) { described_class.call(shop_delivery_neighborhood: neighborhood, params: params) }

      it "fails with an error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when updating with partial params" do
      let(:params) { { amount: 15.0 } }

      subject(:service) { described_class.call(shop_delivery_neighborhood: neighborhood, params: params) }

      it "updates only the provided fields" do
        service
        neighborhood.reload
        expect(neighborhood.name).to eq("Centro")
        expect(neighborhood.amount).to eq(15.0)
      end
    end
  end
end
