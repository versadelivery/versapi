require "rails_helper"

RSpec.describe Users::Organizers::Login do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, email: "john@example.com", password: "password123") }
  let(:params) { { email: "john@example.com", password: "password123" } }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when credentials are valid" do
      before { user }

      it "authenticates user and returns token" do
        expect(service.success?).to be true
        expect(service.user).to eq(user)
        expect(service.token).to be_present

        # Verifica se o token contém as informações corretas
        decoded_token = JWT.decode(
          service.token,
          ENV["JWT_SECRET"],
          true,
          { algorithm: "HS256" }
        ).first

        expect(decoded_token["user_id"]).to eq(user.id)
        expect(decoded_token["shop_id"]).to eq(shop.id)
        expect(decoded_token["role"]).to eq(user.role)
        expect(decoded_token["exp"]).to be_present
      end
    end

    context "when user does not exist" do
      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to eq("User not found")
      end
    end

    context "when password is incorrect" do
      before { user }
      let(:params) { { email: "john@example.com", password: "wrong_password" } }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to eq("Invalid password")
      end
    end
  end
end
