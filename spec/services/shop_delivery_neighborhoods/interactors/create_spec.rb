require "rails_helper"

RSpec.describe ShopDeliveryNeighborhoods::Interactors::Create do
  let(:shop) { create(:shop, approved: true) }
  let!(:shop_delivery_config) do
    ShopDeliveryConfig.create!(shop: shop, delivery_fee_kind: :per_neighborhood, amount: 5.0)
  end

  describe "#call" do
    context "when params are valid" do
      let(:params) { { name: "Centro", amount: 8.0 } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "creates a neighborhood" do
        expect { service }.to change(ShopDeliveryNeighborhood, :count).by(1)
      end

      it "associates neighborhood with the delivery config" do
        service
        neighborhood = service.shop_delivery_neighborhood
        expect(neighborhood.shop_delivery_config).to eq(shop_delivery_config)
        expect(neighborhood.name).to eq("Centro")
        expect(neighborhood.amount).to eq(8.0)
      end
    end

    context "when name is missing" do
      let(:params) { { name: "", amount: 8.0 } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "fails with an error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when creating a duplicate neighborhood name" do
      before do
        ShopDeliveryNeighborhood.create!(shop_delivery_config: shop_delivery_config, name: "Centro", amount: 5.0)
      end

      let(:params) { { name: "Centro", amount: 10.0 } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "fails with uniqueness error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
