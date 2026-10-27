require "rails_helper"

RSpec.describe Customers::Organizers::Login do
  let!(:customer) { create(:customer, email: "customer@example.com", password: "password123", blocked: false) }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when credentials are valid" do
      let(:params) { { email: "customer@example.com", password: "password123" } }

      it "authenticates and returns a token" do
        expect(service.success?).to be true
        expect(service.customer).to eq(customer)
        expect(service.token).to be_present
      end

      it "token encodes customer_id" do
        decoded = JWT.decode(service.token, ENV["JWT_SECRET"], true, algorithm: "HS256").first
        expect(decoded["customer_id"]).to eq(customer.id)
      end
    end

    context "when customer does not exist" do
      let(:params) { { email: "notfound@example.com", password: "password123" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("E-mail ou senha incorretos")
      end
    end

    context "when password is incorrect" do
      let(:params) { { email: "customer@example.com", password: "wrongpassword" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("E-mail ou senha incorretos")
      end
    end

    context "when customer is blocked" do
      before { customer.update!(blocked: true) }
      let(:params) { { email: "customer@example.com", password: "password123" } }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Sua conta foi bloqueada")
      end
    end
  end
end
