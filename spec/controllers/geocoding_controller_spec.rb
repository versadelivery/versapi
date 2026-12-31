require "rails_helper"

RSpec.describe GeocodingController, type: :controller do
  let(:provider) { instance_double(Geo::Providers::Geoapify) }
  let(:place) do
    Geo::Place.new(label: "Rua A, 10, Itapajé", street: "Rua A, 10", road: "Rua A", house_number: "10", neighborhood: "Centro",
                   city: "Itapajé", state: "Ceará", latitude: -3.68, longitude: -39.58)
  end

  before { allow(Geo::Provider).to receive(:current).and_return(provider) }

  describe "GET #autocomplete" do
    it "works during registration, before the shop exists (no shop_id)" do
      allow(provider).to receive(:autocomplete).with(text: "Rua A", bias: nil).and_return([ place ])

      get :autocomplete, params: { q: "Rua A" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"].first).to include("road" => "Rua A", "house_number" => "10", "city" => "Itapajé")
    end

    it "biases the search to an existing shop's location" do
      shop = create(:shop)
      ShopDeliveryConfig.create!(shop: shop, delivery_fee_kind: :to_be_agreed, latitude: -3.68, longitude: -39.58)
      allow(provider).to receive(:autocomplete).with(text: "Rua A", bias: [ -3.68, -39.58 ]).and_return([])

      get :autocomplete, params: { q: "Rua A", shop_id: shop.id }

      expect(response).to have_http_status(:ok)
    end

    it "still rejects a shop_id that does not exist" do
      get :autocomplete, params: { q: "Rua A", shop_id: 0 }
      expect(response).to have_http_status(:not_found)
    end

    it "does not call the provider for very short queries" do
      expect(provider).not_to receive(:autocomplete)
      get :autocomplete, params: { q: "Ru" }
      expect(JSON.parse(response.body)["data"]).to eq([])
    end

    it "separa clusters quando um grupo tem filiais em regiões distantes e intercala resultados" do
      group = create(:shop_group, slug: "rede-distante", name: "Rede Distante")
      shop_sp = create(:shop, group: group, slug: "unidade-sp", name: "Unidade SP", status: :published, approved: true, display_order: 0, latitude: -23.55, longitude: -46.63)
      shop_ce = create(:shop, group: group, slug: "unidade-ce", name: "Unidade CE", status: :published, approved: true, display_order: 1, latitude: -3.68, longitude: -39.58)
      expect(shop_sp.group_id).to eq(shop_ce.group_id)

      place_sp = Geo::Place.new(label: "Rua Major Diogo, São Paulo, SP", street: "Rua Major Diogo", city: "São Paulo", state: "SP", latitude: -23.55, longitude: -46.64)
      place_ce = Geo::Place.new(label: "Rua Major Barreto, Itapajé, Ceará", street: "Rua Major Barreto", city: "Itapajé", state: "Ceará", latitude: -3.68, longitude: -39.58)

      allow(provider).to receive(:autocomplete).with(text: "Major", bias: [ -23.55, -46.63 ]).and_return([ place_sp ])
      allow(provider).to receive(:autocomplete).with(text: "Major", bias: [ -3.68, -39.58 ]).and_return([ place_ce ])

      get :autocomplete, params: { q: "Major", group_slug: "rede-distante" }

      expect(response).to have_http_status(:ok)
      labels = JSON.parse(response.body)["data"].map { |d| d["label"] }
      expect(labels).to eq([ "Rua Major Diogo, São Paulo, SP", "Rua Major Barreto, Itapajé, Ceará" ])
    end
  end

  describe "GET #reverse" do
    it "resolves a pin without a shop" do
      allow(provider).to receive(:reverse).with(latitude: -3.68, longitude: -39.58).and_return(place)

      get :reverse, params: { latitude: "-3.68", longitude: "-39.58" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]).to include("neighborhood" => "Centro", "house_number" => "10")
    end

    it "reports provider outages as 503" do
      allow(provider).to receive(:reverse).and_raise(Geo::Providers::Error, "indisponível")
      get :reverse, params: { latitude: "-3.68", longitude: "-39.58" }
      expect(response).to have_http_status(:service_unavailable)
    end
  end
end
