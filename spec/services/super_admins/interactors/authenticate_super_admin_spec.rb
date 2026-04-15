require "rails_helper"

RSpec.describe SuperAdmins::Interactors::AuthenticateSuperAdmin do
  let!(:super_admin) { create(:super_admin, password: "password123") }

  describe "#call" do
    subject(:service) { described_class.call(super_admin: super_admin, params: params) }

    context "when password is correct" do
      let(:params) { { password: "password123" } }

      it "succeeds" do
        expect(service.success?).to be true
        expect(service.super_admin).to eq(super_admin)
      end
    end

    context "when password is incorrect" do
      let(:params) { { password: "wrongpassword" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Senha inválida")
      end
    end

    context "when super_admin is nil" do
      subject(:service) { described_class.call(super_admin: nil, params: { password: "password123" }) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Super admin não encontrado")
      end
    end
  end
end
