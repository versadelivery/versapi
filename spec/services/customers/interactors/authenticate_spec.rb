require "rails_helper"

RSpec.describe Customers::Interactors::Authenticate do
  let(:customer) { create(:customer, password: "password123", blocked: false) }

  describe "#call" do
    subject(:service) { described_class.call(customer: customer, params: params) }

    context "when password is correct and customer is not blocked" do
      let(:params) { { password: "password123" } }

      it "succeeds" do
        expect(service.success?).to be true
      end
    end

    context "when password is incorrect" do
      let(:params) { { password: "wrongpassword" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("E-mail ou senha incorretos")
      end
    end

    context "when customer is blocked" do
      let(:customer) { create(:customer, password: "password123", blocked: true) }
      let(:params) { { password: "password123" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Sua conta foi bloqueada")
      end
    end

    context "when customer is nil" do
      subject(:service) { described_class.call(customer: nil, params: { password: "password123" }) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("E-mail ou senha incorretos")
      end
    end
  end
end
