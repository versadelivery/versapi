require "rails_helper"

RSpec.describe Users::Interactors::ValidateResetToken do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop) }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when token is valid and not expired" do
      before do
        user.update!(
          reset_password_token: "valid_token_abc123",
          reset_password_sent_at: 1.hour.ago
        )
      end
      let(:params) { { token: "valid_token_abc123" } }

      it "succeeds and sets user in context" do
        expect(service.success?).to be true
        expect(service.user).to eq(user)
      end
    end

    context "when token is expired (older than 2 hours)" do
      before do
        user.update!(
          reset_password_token: "expired_token",
          reset_password_sent_at: 3.hours.ago
        )
      end
      let(:params) { { token: "expired_token" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Token inválido ou expirado")
      end
    end

    context "when token does not exist" do
      let(:params) { { token: "nonexistent_token" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Token inválido ou expirado")
      end
    end

    context "when token is blank" do
      let(:params) { { token: "" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Token é obrigatório")
      end
    end

    context "when reset_password_sent_at is nil" do
      before do
        user.update_columns(
          reset_password_token: "token_no_date",
          reset_password_sent_at: nil
        )
      end
      let(:params) { { token: "token_no_date" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Token inválido ou expirado")
      end
    end
  end
end
