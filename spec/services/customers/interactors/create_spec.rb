require "rails_helper"

RSpec.describe Customers::Interactors::Create do
  describe "#call" do
    subject(:service) { described_class.call(params: params) }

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
      it "creates a customer" do
        expect { service }.to change(Customer, :count).by(1)
        expect(service.success?).to be true
        expect(service.customer.email).to eq("johndoe@example.com")
      end
    end

    context "with duplicate email" do
      before { create(:customer, email: "johndoe@example.com") }

      it "fails with translated error" do
        expect(service.success?).to be false
        expect(service.error).to include("Este email já está em uso")
      end
    end

    context "with duplicate cellphone" do
      before { create(:customer, cellphone: "11999999999") }

      it "fails with translated error" do
        expect(service.success?).to be false
        expect(service.error).to include("Este celular já está em uso")
      end
    end

    context "with missing name" do
      let(:params) { valid_params.merge(name: "") }

      it "fails with translated error" do
        expect(service.success?).to be false
        expect(service.error).to include("Nome é obrigatório")
      end
    end

    context "with password too short" do
      let(:params) { valid_params.merge(password: "abc") }

      it "fails with translated error" do
        expect(service.success?).to be false
        expect(service.error).to include("Senha deve ter no mínimo 6 caracteres")
      end
    end
  end
end
