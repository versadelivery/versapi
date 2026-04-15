require "rails_helper"

RSpec.describe Users::Interactors::FindUserByEmail do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, email: "john@example.com") }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when user exists" do
      before { user }
      let(:params) { { email: "john@example.com" } }

      it "sets user in context" do
        expect(service.success?).to be true
        expect(service.user).to eq(user)
        expect(service.user_exists).to be true
      end
    end

    context "when user does not exist" do
      let(:params) { { email: "notfound@example.com" } }

      it "sets user to nil and user_exists to false" do
        expect(service.success?).to be true
        expect(service.user).to be_nil
        expect(service.user_exists).to be false
      end
    end

    context "when email is blank" do
      let(:params) { { email: "" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("E-mail é obrigatório")
      end
    end

    context "when email is missing" do
      let(:params) { {} }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("E-mail é obrigatório")
      end
    end
  end
end
