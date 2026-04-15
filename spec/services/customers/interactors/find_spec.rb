require "rails_helper"

RSpec.describe Customers::Interactors::Find do
  let!(:customer) { create(:customer, email: "customer@example.com") }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when customer exists" do
      let(:params) { { email: "customer@example.com" } }

      it "sets customer in context" do
        expect(service.success?).to be true
        expect(service.customer).to eq(customer)
      end
    end

    context "when customer does not exist" do
      let(:params) { { email: "notfound@example.com" } }

      it "sets customer to nil" do
        expect(service.success?).to be true
        expect(service.customer).to be_nil
      end
    end
  end
end
