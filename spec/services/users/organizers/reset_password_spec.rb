require "rails_helper"

RSpec.describe Users::Organizers::ResetPassword do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, password: "oldpassword") }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when token is valid and passwords match" do
      before do
        user.update!(
          reset_password_token: "valid_token",
          reset_password_sent_at: 30.minutes.ago
        )
      end
      let(:params) { { token: "valid_token", password: "newpassword", password_confirmation: "newpassword" } }

      it "resets the password successfully" do
        expect(service.success?).to be true
        expect(user.reload.authenticate("newpassword")).to be_truthy
      end

      it "clears reset token" do
        service
        expect(user.reload.reset_password_token).to be_nil
      end
    end

    context "when token is invalid" do
      let(:params) { { token: "bad_token", password: "newpassword", password_confirmation: "newpassword" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Token inválido ou expirado")
      end
    end

    context "when token is expired" do
      before do
        user.update!(
          reset_password_token: "expired_token",
          reset_password_sent_at: 5.hours.ago
        )
      end
      let(:params) { { token: "expired_token", password: "newpassword", password_confirmation: "newpassword" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Token inválido ou expirado")
      end
    end

    context "when passwords do not match" do
      before do
        user.update!(
          reset_password_token: "valid_token",
          reset_password_sent_at: 30.minutes.ago
        )
      end
      let(:params) { { token: "valid_token", password: "newpassword", password_confirmation: "different" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("As senhas não coincidem")
      end
    end
  end
end
