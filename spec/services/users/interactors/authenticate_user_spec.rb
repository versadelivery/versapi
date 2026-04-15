require "rails_helper"

RSpec.describe Users::Interactors::AuthenticateUser do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, password: "password123") }
  let(:params) { { password: "password123" } }

  describe "#call" do
    subject(:service) { described_class.call(user: user, params: params) }

    context "when password is correct" do
      it "authenticates the user" do
        expect(service.success?).to be true
        expect(service.user).to eq(user)
      end
    end

    context "when password is incorrect" do
      let(:params) { { password: "wrong_password" } }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to eq("E-mail ou senha incorretos")
      end
    end

    context "when user is not present" do
      subject(:service) { described_class.call(user: nil, params: params) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to eq("E-mail ou senha incorretos")
      end
    end
  end
end
