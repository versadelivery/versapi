require "rails_helper"

RSpec.describe Users::Interactors::Create do
  let(:shop) { create(:shop) }
  let(:valid_params) do
    {
      name: "Test User",
      email: "testuser@example.com",
      password: "password123",
      role: "employee"
    }
  end

  describe "#call" do
    subject(:service) { described_class.call(params: valid_params, shop_id: shop.id) }

    context "with valid params" do
      it "creates a user" do
        expect { service }.to change(User, :count).by(1)
        expect(service.success?).to be true
        expect(service.user).to be_a(User)
        expect(service.user.email).to eq("testuser@example.com")
      end

      it "associates the user with the shop" do
        expect(service.user.shop).to eq(shop)
      end
    end

    context "with invalid email" do
      let(:valid_params) { super().merge(email: "not-an-email") }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "with duplicate email" do
      before { create(:user, shop: shop, email: "testuser@example.com") }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
