require "rails_helper"

RSpec.describe Users::Interactors::UpdatePassword do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, password: "oldpassword") }

  describe "#call" do
    subject(:service) { described_class.call(user: user, params: params) }

    context "when passwords are valid and match" do
      let(:params) { { password: "newpassword", password_confirmation: "newpassword" } }

      it "updates the user password" do
        expect(service.success?).to be true
        expect(user.reload.authenticate("newpassword")).to be_truthy
      end

      it "clears the reset token" do
        user.update!(reset_password_token: "some_token", reset_password_sent_at: Time.current)
        service
        expect(user.reload.reset_password_token).to be_nil
        expect(user.reload.reset_password_sent_at).to be_nil
      end
    end

    context "when passwords do not match" do
      let(:params) { { password: "newpassword", password_confirmation: "different" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("As senhas não coincidem")
      end
    end

    context "when password is blank" do
      let(:params) { { password: "", password_confirmation: "" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Senha é obrigatória")
      end
    end

    context "when password_confirmation is blank" do
      let(:params) { { password: "newpassword", password_confirmation: "" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Confirmação de senha é obrigatória")
      end
    end

    context "when password is too short" do
      let(:params) { { password: "abc", password_confirmation: "abc" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("A senha deve ter no mínimo 6 caracteres")
      end
    end
  end
end
