require "rails_helper"

RSpec.describe Shops::Interactors::CreateOwner do
  let(:shop) { create(:shop) }
  let(:shop_user_params) do
    {
      name: "John Doe",
      email: "john@example.com",
      password: "password123"
    }
  end

  describe "#call" do
    subject(:service) { described_class.call(shop: shop, shop_user_params: shop_user_params) }

    context "when params are valid" do
      it "creates a shop user with owner role" do
        expect { service }.to change(ShopUser, :count).by(1)

        user = service.user
        expect(user).to be_persisted
        expect(user.role).to eq("owner")
        expect(user.shop).to eq(shop)
        expect(user.name).to eq(shop_user_params[:name])
        expect(user.email).to eq(shop_user_params[:email])
      end
    end

    context "when params are invalid" do
      let(:shop_user_params) { { name: "", email: "", password: "" } }

      it "fails with error message" do
        expect { service }.not_to change(ShopUser, :count)
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
