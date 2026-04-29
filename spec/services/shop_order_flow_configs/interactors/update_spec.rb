require "rails_helper"

RSpec.describe ShopOrderFlowConfigs::Interactors::Update do
  let(:shop) { create(:shop, approved: true) }

  describe "#call" do
    context "when shop has no config yet and valid statuses are provided" do
      let(:params) { { statuses: %w[received accepted in_preparation delivered] } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "creates the config" do
        service
        expect(shop.shop_order_flow_config).to be_present
        expect(shop.shop_order_flow_config.statuses).to eq(%w[received accepted in_preparation delivered])
      end

      it "returns the config" do
        expect(service.shop_order_flow_config).to be_a(ShopOrderFlowConfig)
      end
    end

    context "when updating existing config with valid statuses" do
      let!(:config) { create(:shop_order_flow_config, shop: shop) }
      let(:params) { { statuses: %w[received in_preparation delivered] } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "updates the statuses" do
        service
        expect(config.reload.statuses).to eq(%w[received in_preparation delivered])
      end
    end

    context "when removing a status that has active orders" do
      let!(:config) { create(:shop_order_flow_config, shop: shop, statuses: %w[received accepted in_preparation delivered]) }
      let!(:active_order) { create(:order, shop: shop, status: :accepted) }
      let(:params) { { statuses: %w[received in_preparation delivered] } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "fails with an error about active orders" do
        expect(service.success?).to be false
        expect(service.error).to include("Não é possível remover")
      end
    end

    context "when removing a status with no active orders" do
      let!(:config) { create(:shop_order_flow_config, shop: shop, statuses: %w[received accepted in_preparation delivered]) }
      let(:params) { { statuses: %w[received in_preparation delivered] } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end
    end

    context "when statuses param is not provided" do
      let!(:config) { create(:shop_order_flow_config, shop: shop) }
      let(:params) { {} }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end
    end
  end
end
