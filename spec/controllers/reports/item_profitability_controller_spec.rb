require "rails_helper"

RSpec.describe Reports::ItemProfitabilityController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    let(:start_date) { "2026-02-01" }
    let(:end_date) { "2026-02-28" }

    before do
      group = create(:catalog_group, shop: shop, name: "Bebidas")
      catalog_item = create(:catalog_item, catalog_group: group, name: "Coca-Cola", cost: 3.0)

      order = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
      create(:order_item, order: order, catalog_item: catalog_item, name: "Coca-Cola", quantity: 5, price: 10.0, total_price: 50.0)
    end

    it "returns success" do
      get :index, params: { start_date: start_date, end_date: end_date }

      expect(response).to have_http_status(:ok)
    end

    it "returns items data with profitability" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["items"]).to be_present
      expect(body["items"].first["name"]).to eq("Coca-Cola")
      expect(body["items"].first["revenue"]).to eq(50.0)
      expect(body["items"].first["total_cost"]).to eq(15.0)
      expect(body["items"].first["profit"]).to eq(35.0)
    end

    it "returns summary" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]).to be_present
      expect(body["summary"]["total_revenue"]).to eq(50.0)
      expect(body["summary"]["total_profit"]).to eq(35.0)
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      other_group = create(:catalog_group, shop: other_shop)
      other_item = create(:catalog_item, catalog_group: other_group, cost: 1.0)
      other_order = create(:order, shop: other_shop, total_price: 9999.0, paid_at: "2026-02-10", status: :delivered)
      create(:order_item, order: other_order, catalog_item: other_item, name: "Other", quantity: 1, price: 100.0, total_price: 100.0)

      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      names = body["items"].map { |i| i["name"] }
      expect(names).not_to include("Other")
    end

    it "returns error when start_date is missing" do
      get :index, params: { end_date: end_date }

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "GET #index without authentication" do
    it "returns unauthorized" do
      request.headers["Authorization"] = nil

      get :index, params: { start_date: "2026-02-01", end_date: "2026-02-28" }

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
