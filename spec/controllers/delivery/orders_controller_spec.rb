require "rails_helper"

RSpec.describe Delivery::OrdersController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:delivery_person) { create(:user, shop: shop, role: :delivery_man) }

  def auth_token
    Auth::Jwt::EncodeToken.call(user: delivery_person).token
  end

  before do
    ENV["JWT_SECRET"] ||= "test-secret"
    request.headers["Authorization"] = "Bearer #{auth_token}"
  end

  describe "GET #index" do
    it "returns orders assigned to the delivery person" do
      order = create(:order, shop: shop, status: :ready, delivery_person_user_id: delivery_person.id)
      create(:order, shop: shop, status: :ready) # other delivery person

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      ids = data.map { |d| d["id"].to_i }
      expect(ids).to include(order.id)
    end

    it "includes item_type and weight so weighed items are not shown as 1x" do
      order = create(:order, shop: shop, status: :ready, delivery_person_user_id: delivery_person.id)
      group = create(:catalog_group, shop: shop)
      catalog_item = create(:catalog_item, catalog_group: group, price: 12.0, item_type: :weight_per_kg)
      create(:order_item, order: order, catalog_item: catalog_item, item_type: :weight_per_kg,
                          price: 12.0, quantity: 1, weight: 2.2, total_price: 26.4)

      get :index

      item = JSON.parse(response.body)["data"].first["attributes"]["items"].first
      expect(item).to include("item_type" => "weight_per_kg", "weight" => 2.2)
    end

    it "requires delivery_man role" do
      owner = create(:user, shop: shop, role: :owner)
      request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: owner).token}"
      get :index
      expect(response).to have_http_status(:forbidden)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :index
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "PUT #update" do
    let!(:order) do
      create(:order, shop: shop, status: :ready, delivery_person_user_id: delivery_person.id)
    end

    it "updates order status for valid transition" do
      put :update, params: { id: order.id, order: { status: "left_for_delivery" } }
      expect(response).to have_http_status(:ok)
      expect(order.reload.status).to eq("left_for_delivery")
    end

    it "returns 422 for invalid transition" do
      put :update, params: { id: order.id, order: { status: "delivered" } }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "returns 422 for order not belonging to delivery person" do
      other_order = create(:order, shop: shop, status: :ready)
      put :update, params: { id: other_order.id, order: { status: "left_for_delivery" } }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
