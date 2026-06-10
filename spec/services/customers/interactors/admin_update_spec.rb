require "rails_helper"

RSpec.describe Customers::Interactors::AdminUpdate do
  let(:customer) { create(:customer, name: "Original Name", email: "original@example.com", cellphone: "11999990000") }

  describe "#call" do
    context "when updating name" do
      let(:params) { { name: "New Name" } }

      subject(:service) { described_class.call(customer_id: customer.id, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "updates the name" do
        service
        expect(customer.reload.name).to eq("New Name")
      end

      it "returns the updated customer" do
        expect(service.customer).to eq(customer)
        expect(service.customer.name).to eq("New Name")
      end
    end

    context "when updating email" do
      let(:params) { { email: "newemail@example.com" } }

      subject(:service) { described_class.call(customer_id: customer.id, params: params) }

      it "updates the email" do
        service
        expect(customer.reload.email).to eq("newemail@example.com")
      end
    end

    context "when updating cellphone with formatting" do
      let(:params) { { cellphone: "(11) 99999-8888" } }

      subject(:service) { described_class.call(customer_id: customer.id, params: params) }

      it "normalizes the cellphone" do
        service
        expect(customer.reload.cellphone).to eq("11999998888")
      end
    end

    context "when updating multiple attributes" do
      let(:params) { { name: "Full Update", email: "full@example.com", cellphone: "(21) 98765-4321" } }

      subject(:service) { described_class.call(customer_id: customer.id, params: params) }

      it "updates all provided fields" do
        service
        customer.reload
        expect(customer.name).to eq("Full Update")
        expect(customer.email).to eq("full@example.com")
        expect(customer.cellphone).to eq("21987654321")
      end
    end

    context "when customer does not exist" do
      subject(:service) { described_class.call(customer_id: 99999, params: { name: "Test" }) }

      it "fails with an error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when params are empty" do
      let(:params) { {} }

      subject(:service) { described_class.call(customer_id: customer.id, params: params) }

      it "succeeds without modifying the customer" do
        service
        expect(customer.reload.name).to eq("Original Name")
      end
    end
  end
end
