require "rails_helper"

RSpec.describe Users::Interactors::FindUser do
  let(:shop) { create(:shop) }
  let(:shop_user) { create(:shop_user, shop: shop, email: "john@example.com") }
  let(:params) { { email: "john@example.com" } }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when user exists" do
      before { shop_user }

      it "finds the user" do
        expect(service.success?).to be true
        expect(service.user).to eq(shop_user)
      end
    end

    context "when user does not exist" do
      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to eq("User not found")
      end
    end
  end
end
