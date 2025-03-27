require "rails_helper"

RSpec.describe Shops::Interactors::CreateOwner do
  let(:shop) { create(:shop) }
  let(:user_params) do
    {
      name: "John Doe",
      email: "john@example.com",
      password: "password123"
    }
  end

  describe "#call" do
    subject(:service) { described_class.call(shop: shop, user_params: user_params) }

    context "when params are valid" do
      it "creates a user with owner role" do
        expect { service }.to change(User, :count).by(1)

        user = service.user
        expect(user).to be_persisted
        expect(user.role).to eq("owner")
        expect(user.shop).to eq(shop)
        expect(user.name).to eq(user_params[:name])
        expect(user.email).to eq(user_params[:email])
      end
    end

    context "when params are invalid" do
      let(:user_params) { { name: "", email: "", password: "" } }

      it "fails with error message" do
        expect { service }.not_to change(User, :count)
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
