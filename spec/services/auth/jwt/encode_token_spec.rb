require "rails_helper"

RSpec.describe Auth::Jwt::EncodeToken do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop) }
  let(:super_admin) { create(:super_admin) }

  describe "#call" do
    subject(:service) { described_class.call(user: user) }

    context "when user is present" do
      it "generates a valid JWT token" do
        expect(service.success?).to be true
        expect(service.token).to be_present

        decoded_token = JWT.decode(
          service.token,
          ENV["JWT_SECRET"],
          true,
          { algorithm: "HS256" }
        ).first

        expect(decoded_token["user_id"]).to eq(user.id)
        expect(decoded_token["exp"]).to be_present
      end
    end

    context "when user is impersonated by a super admin" do
      subject(:service) do
        described_class.call(user: user, impersonated_by_super_admin_id: super_admin.id)
      end

      it "includes the impersonation claim" do
        expect(service.success?).to be true

        decoded_token = JWT.decode(
          service.token,
          ENV["JWT_SECRET"],
          true,
          { algorithm: "HS256" }
        ).first

        expect(decoded_token["user_id"]).to eq(user.id)
        expect(decoded_token["impersonated_by_super_admin_id"]).to eq(super_admin.id)
      end
    end

    context "when user is not present" do
      subject(:service) { described_class.call(user: nil) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to eq("Usuário não encontrado")
      end
    end

    context "when JWT encoding fails" do
      before do
        allow(JWT).to receive(:encode).and_raise(JWT::EncodeError)
      end

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to eq("Erro ao gerar token")
      end
    end
  end
end
