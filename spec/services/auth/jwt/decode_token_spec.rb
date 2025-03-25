require "rails_helper"

RSpec.describe Auth::Jwt::DecodeToken do
  let(:shop) { create(:shop) }
  let(:user) { create(:shop_user, shop: shop) }
  let(:token) do
    Auth::Jwt::EncodeToken.call(user: user).token
  end

  describe "#call" do
    subject(:service) { described_class.call(token: token) }

    context "when token is valid" do
      it "decodes the token successfully" do
        expect(service.success?).to be true
        expect(service.decoded_token).to be_present

        decoded_token = service.decoded_token.first
        expect(decoded_token["user_id"]).to eq(user.id)
        expect(decoded_token["shop_id"]).to eq(shop.id)
        expect(decoded_token["role"]).to eq(user.role)
        expect(decoded_token["exp"]).to be_present
      end
    end

    context "when token is expired" do
      let(:expired_token) do
        payload = {
          user_id: user.id,
          shop_id: shop.id,
          role: user.role,
          exp: 1.day.ago.to_i
        }
        JWT.encode(payload, ENV["JWT_SECRET"], "HS256")
      end

      subject(:service) { described_class.call(token: expired_token) }

      it "fails with expired token message" do
        expect(service.success?).to be false
        expect(service.error).to eq("Token expirado")
      end
    end

    context "when token is invalid" do
      subject(:service) { described_class.call(token: "invalid_token") }

      it "fails with invalid token message" do
        expect(service.success?).to be false
        expect(service.error).to eq("Token inválido")
      end
    end
  end
end
