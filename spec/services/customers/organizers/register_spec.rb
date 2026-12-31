require "rails_helper"

RSpec.describe Customers::Organizers::Register do
  describe "#call" do
    let!(:group) { create(:shop_group) }
    subject(:service) { described_class.call(params: params, group: group) }

    let(:valid_params) do
      {
        name: "John Doe",
        email: "johndoe@example.com",
        cellphone: "11999999999",
        password: "password123"
      }
    end
    let(:params) { valid_params }

    context "with valid params" do
      it "creates a customer and returns a token" do
        expect(service.success?).to be true
        expect(service.customer).to be_a(Customer)
        expect(service.token).to be_present
      end

      it "token encodes customer_id" do
        decoded = JWT.decode(service.token, ENV["JWT_SECRET"], true, algorithm: "HS256").first
        expect(decoded["customer_id"]).to eq(service.customer.id)
      end
    end

    context "with invalid params" do
      let(:params) { valid_params.merge(email: "") }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
