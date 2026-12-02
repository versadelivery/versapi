require "rails_helper"

RSpec.describe DeliveryQuotesController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let!(:config) { create(:shop_delivery_config, :per_km, shop: shop, min_value_free_delivery: 100.0) }
  let(:group) { create(:catalog_group, shop: shop) }
  let(:provider) { instance_double(Geo::Providers::Geoapify) }

  before do
    allow(Geo::Provider).to receive(:current).and_return(provider)
    allow(provider).to receive(:route).and_return(Geo::Route.new(distance_km: 4.5, duration_minutes: 12))
  end

  describe "POST #create" do
    it "returns 0 and item reason when a qualifying shop item is in catalog_item_ids" do
      pizza = create(
        :catalog_item,
        catalog_group: group,
        name: "Pizza Calabresa",
        free_delivery_enabled: true,
        free_delivery_scope: :max_distance,
        free_delivery_max_distance_km: 5.0
      )

      post :create, params: {
        shop_id: shop.id,
        latitude: -3.69,
        longitude: -39.59,
        items_total: 45.0,
        catalog_item_ids: [ pizza.id ]
      }

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data["amount"]).to eq(0.0)
      expect(data["free_delivery_reason"]).to eq("item")
      expect(data["free_delivery_item_name"]).to eq("Pizza Calabresa")
    end

    it "ignores catalog_item_ids belonging to another shop" do
      other_shop = create(:shop, approved: true)
      other_group = create(:catalog_group, shop: other_shop)
      foreign_item = create(
        :catalog_item,
        catalog_group: other_group,
        free_delivery_enabled: true,
        free_delivery_scope: :all_areas
      )

      post :create, params: {
        shop_id: shop.id,
        latitude: -3.69,
        longitude: -39.59,
        items_total: 45.0,
        catalog_item_ids: [ foreign_item.id ]
      }

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data["amount"]).to eq(8.0)
      expect(data["free_delivery_reason"]).to be_nil
    end
  end
end
