require "rails_helper"

RSpec.describe Customers::Interactors::Create do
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
      it "creates a customer" do
        expect { service }.to change(Customer, :count).by(1)
        expect(service.success?).to be true
        expect(service.customer.email).to eq("johndoe@example.com")
      end
    end

    context "when the phone already has a registration made only from the phone (PDV or order without account)" do
      let!(:phone_only) do
        Customers::Interactors::FindOrCreateByPhone.call(phone: "11999999999", name: "Maria da Loja", group: group).customer
      end

      it "turns it into the real account instead of creating a second customer or refusing" do
        expect { service }.not_to change(Customer, :count)

        expect(service.success?).to be true
        expect(service.customer.id).to eq(phone_only.id)
        expect(phone_only.reload).to have_attributes(email: "johndoe@example.com", name: "John Doe")
        expect(phone_only.authenticate("password123")).to be_truthy
        expect(phone_only).not_to be_temp_email
      end

      it "accepts the masked phone typed on the site" do
        result = described_class.call(params: valid_params.merge(cellphone: "11 99999-9999"), group: group)

        expect(result.success?).to be true
        expect(result.customer.id).to eq(phone_only.id)
      end
    end

    context "with a masked phone and no previous registration" do
      it "stores the digits only" do
        expect(described_class.call(params: valid_params.merge(cellphone: "(11) 98888-7777"), group: group).customer.cellphone).to eq("11988887777")
      end
    end

    context "with duplicate email" do
      before { create(:customer, group: group, email: "johndoe@example.com") }

      it "fails with translated error" do
        expect(service.success?).to be false
        expect(service.error).to include("Este email já está em uso")
      end
    end

    context "with duplicate cellphone" do
      before { create(:customer, group: group, cellphone: "11999999999") }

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
