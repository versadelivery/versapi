require "rails_helper"

RSpec.describe Reports::VisitorsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    let(:visit) { create(:ahoy_visit) }

    before do
      create(:ahoy_event, visit: visit, name: "catalog_view", properties: { "shop_id" => shop.id.to_s }, time: Time.current)
      create(:order, shop: shop, total_price: 100.0, paid_at: Time.current, status: :delivered)
    end

    it "returns success" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      expect(response).to have_http_status(:ok)
    end

    it "returns breakdown array" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["breakdown"]).to be_an(Array)
    end

    it "returns summary with visitor metrics" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]).to include(
        "total_unique_visitors",
        "total_orders",
        "conversion_rate_percentage"
      )
    end

    it "excludes events from other shops" do
      other_shop = create(:shop)
      other_visit = create(:ahoy_visit)
      create(:ahoy_event, visit: other_visit, name: "catalog_view", properties: { "shop_id" => other_shop.id.to_s }, time: Time.current)

      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]["total_unique_visitors"]).to eq(1)
    end
  end

  describe "GET #index without authentication" do
    it "returns unauthorized" do
      request.headers["Authorization"] = nil

      get :index, params: { start_date: "2026-01-01", end_date: "2026-01-31" }

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
