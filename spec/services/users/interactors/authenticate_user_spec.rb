require "rails_helper"

RSpec.describe Users::Interactors::AuthenticateUser do
  let(:shop) { create(:shop) }
  let(:shop_user) { create(:shop_user, shop: shop, password: "password123") }
  let(:params) { { password: "password123" } }

  describe "#call" do
    subject(:service) { described_class.call(user: shop_user, params: params) }

    context "when password is correct" do
      it "authenticates the user" do
        expect(service.success?).to be true
        expect(service.user).to eq(shop_user)
      end
    end

    context "when password is incorrect" do
      let(:params) { { password: "wrong_password" } }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to eq("Invalid password")
      end
    end

    context "when user is not present" do
      subject(:service) { described_class.call(user: nil, params: params) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to eq("User not found")
      end
    end
  end
end
