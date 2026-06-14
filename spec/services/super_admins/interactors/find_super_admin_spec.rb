require "rails_helper"

RSpec.describe SuperAdmins::Interactors::FindSuperAdmin do
  let!(:super_admin) { create(:super_admin, email: "admin@versa.com") }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when super admin exists" do
      let(:params) { { email: "admin@versa.com" } }

      it "sets super_admin in context" do
        expect(service.success?).to be true
        expect(service.super_admin).to eq(super_admin)
      end
    end

    context "when super admin does not exist" do
      let(:params) { { email: "notfound@versa.com" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Super admin não encontrado")
      end
    end
  end
end
