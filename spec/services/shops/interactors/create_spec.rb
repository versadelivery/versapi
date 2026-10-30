require "rails_helper"

RSpec.describe Shops::Interactors::Create do
  let(:shop_params) do
    {
      name: "My Shop",
      cellphone: "(11) 99999-9999",
      address_street: "Rua Major Joaquim Alexandre",
      address_number: "120",
      address_complement: "Sala 2",
      address_neighborhood: "Centro",
      address_city: "Itapajé",
      address_state: "CE"
    }
  end

  describe "#call" do
    subject(:service) { described_class.call(shop_params: shop_params) }

    context "when params are valid" do
      it "creates a shop" do
        expect { service }.to change(Shop, :count).by(1)

        shop = service.shop
        expect(shop).to be_persisted
        expect(shop.name).to eq(shop_params[:name])
        expect(shop.cellphone).to eq(shop_params[:cellphone])
      end
    end

    context "address" do
      it "builds the full address text from the structured fields" do
        expect(service.shop.address).to eq("Rua Major Joaquim Alexandre, 120 - Sala 2 - Centro, Itapajé/CE")
      end

      it "keeps an address text sent by the client" do
        result = described_class.call(shop_params: shop_params.merge(address: "Endereço digitado"))
        expect(result.shop.address).to eq("Endereço digitado")
      end

      it "stores the structured address without surrounding whitespace" do
        result = described_class.call(shop_params: shop_params.merge(address_street: "  Rua A  ", address_complement: "   "))
        expect(result.shop.address_street).to eq("Rua A")
        expect(result.shop.address_complement).to be_nil
      end

      %i[address_street address_number address_neighborhood address_city address_state].each do |field|
        it "requires #{field}" do
          result = described_class.call(shop_params: shop_params.merge(field => " "))
          expect(result.success?).to be false
          expect(Shop.where(name: "My Shop")).to be_empty
        end
      end
    end

    context "when params are invalid" do
      let(:shop_params) { { name: "", cellphone: "" } }

      it "fails with error message" do
        expect { service }.not_to change(Shop, :count)
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
