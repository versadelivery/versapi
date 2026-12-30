require "rails_helper"

RSpec.describe Users::Interactors::ValidateShopApproval do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  describe "#call" do
    subject(:service) { described_class.call(user: user) }

    context "when user's shop is approved" do
      it "succeeds" do
        expect(service.success?).to be true
      end
    end

    context "when user's shop is not approved" do
      let(:shop) { create(:shop, approved: false) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("aprovada")
      end
    end

    context "quando a loja está bloqueada" do
      let(:shop) { create(:shop, approved: false, blocked_at: Time.current, blocked_reason: "Segredo") }

      it "falha dizendo que está bloqueada, sem o motivo" do
        expect(service.error).to eq("Sua loja está bloqueada. Fale com o suporte da Versa.")
      end
    end

    context "when user is nil" do
      subject(:service) { described_class.call(user: nil) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Usuário não encontrado")
      end
    end
  end
end
