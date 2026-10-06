require "rails_helper"

RSpec.describe Shop, "address" do
  describe ".compose_address" do
    it "joins street, number, complement, neighborhood and city" do
      address = described_class.compose_address(
        address_street: "Rua A", address_number: "10", address_complement: "Loja 3", address_neighborhood: "Centro", address_city: "Itapajé"
      )
      expect(address).to eq("Rua A, 10 - Loja 3 - Centro, Itapajé")
    end

    it "skips blank parts" do
      expect(described_class.compose_address(address_street: "Rua A", address_number: "10", address_city: "Itapajé")).to eq("Rua A, 10 - Itapajé")
    end
  end

  it "does not require the structured address for existing shops (only for registration)" do
    expect(build(:shop)).to be_valid
  end

  it "requires street, number, neighborhood and city when the registration flag is on" do
    shop = build(:shop, require_address: true)
    expect(shop).not_to be_valid
    expect(shop.errors.full_messages).to include("Rua é obrigatória", "Número é obrigatório", "Bairro é obrigatório", "Cidade é obrigatória")
  end

  it "limits the length of the address fields" do
    shop = build(:shop, address_street: "a" * 200, address_number: "1" * 30)
    expect(shop).not_to be_valid
  end
end
