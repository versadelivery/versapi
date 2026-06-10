require "rails_helper"

RSpec.describe SuperAdmins::Organizers::Login do
  let!(:super_admin) { create(:super_admin, email: "admin@versa.com", password: "password123") }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when credentials are valid" do
      let(:params) { { email: "admin@versa.com", password: "password123" } }

      it "authenticates and returns a token" do
        expect(service.success?).to be true
        expect(service.super_admin).to eq(super_admin)
        expect(service.token).to be_present
      end

      it "token encodes super_admin_id" do
        decoded = JWT.decode(service.token, ENV["JWT_SECRET"], true, algorithm: "HS256").first
        expect(decoded["super_admin_id"]).to eq(super_admin.id)
      end
    end

    context "when super admin is not found" do
      let(:params) { { email: "notfound@versa.com", password: "password123" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Super admin não encontrado")
      end
    end

    context "when password is incorrect" do
      let(:params) { { email: "admin@versa.com", password: "wrongpassword" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Senha inválida")
      end
    end
  end
end
