require "rails_helper"

RSpec.describe Shops::Geocoder do
  describe ".fill_coordinates" do
    let(:shop) do
      create(
        :shop,
        address: "Rua Isac Teles, 873 - Esmerino Gomes, Itapajé/CE",
        address_street: "Rua Isac Teles",
        address_number: "873",
        address_neighborhood: "Esmerino Gomes",
        address_city: "Itapajé",
        address_state: "CE",
        latitude: nil,
        longitude: nil
      )
    end

    it "preenche latitude e longitude a partir do endereço da loja" do
      place = Geo::Place.new(label: "Itapajé, CE", latitude: -3.6867, longitude: -39.5861)
      provider = instance_double(Geo::Providers::Geoapify)
      allow(Geo::Provider).to receive(:current).and_return(provider)
      allow(provider).to receive(:autocomplete).and_return([ place ])

      coords = described_class.fill_coordinates(shop, force: true)

      expect(coords).to eq([ -3.6867, -39.5861 ])
      expect(shop.reload.latitude).to eq(-3.6867)
      expect(shop.reload.longitude).to eq(-39.5861)
    end

    it "usa fallback de cidade/UF quando a rua não é encontrada" do
      city_place = Geo::Place.new(label: "Itapajé, CE", latitude: -3.6867, longitude: -39.5861)
      provider = instance_double(Geo::Providers::Geoapify)
      allow(Geo::Provider).to receive(:current).and_return(provider)
      allow(provider).to receive(:autocomplete) do |text:|
        text == "Itapajé, CE" ? [ city_place ] : []
      end

      coords = described_class.fill_coordinates(shop, force: true)

      expect(coords).to eq([ -3.6867, -39.5861 ])
    end

    it "nunca levanta erro quando o provedor falha" do
      provider = instance_double(Geo::Providers::Geoapify)
      allow(Geo::Provider).to receive(:current).and_return(provider)
      allow(provider).to receive(:autocomplete).and_raise(Geo::Providers::Error, "Indisponível")

      expect(described_class.fill_coordinates(shop, force: true)).to be_nil
      expect(shop.reload.latitude).to be_nil
    end
  end
end
