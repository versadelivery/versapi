require "rails_helper"

RSpec.describe Orders::Interactors::ValidateShopApproval do
  describe "#call" do
    subject(:service) { described_class.call(shop: shop) }

    context "when shop is approved and open" do
      let(:shop) { create(:shop, approved: true) }
      before { allow(shop).to receive(:is_closed?).and_return(false) }

      it "succeeds" do
        expect(service.success?).to be true
      end
    end

    context "when shop is not approved" do
      let(:shop) { create(:shop, approved: false) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("disponível para pedidos")
      end
    end

    context "quando a loja está bloqueada" do
      let(:shop) { create(:shop, approved: false, blocked_at: Time.current) }

      it "recusa o pedido" do
        expect(service.error).to include("disponível para pedidos")
      end
    end

    context "when shop is closed" do
      let(:shop) { create(:shop, approved: true) }
      before { allow(shop).to receive(:is_closed?).and_return(true) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("fechada")
      end
    end

    context "when shop is nil" do
      let(:shop) { nil }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("não encontrada")
      end
    end
  end
end
