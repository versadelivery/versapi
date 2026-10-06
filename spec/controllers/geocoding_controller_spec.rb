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
