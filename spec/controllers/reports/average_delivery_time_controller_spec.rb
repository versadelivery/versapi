require "rails_helper"

RSpec.describe Reports::AverageDeliveryTimeController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    before do
      create(:order, shop: shop, status: :delivered,
             left_for_delivery_at: 1.hour.ago, delivered_at: 30.minutes.ago,
             created_at: Time.current)
    end

    it "returns success" do
      get :index, params: { start_date: Date.current.to_s, end_date: Date.current.to_s }

      expect(response).to have_http_status(:ok)
    end

    it "returns data array with daily breakdown" do
      get :index, params: { start_date: Date.current.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["data"]).to be_an(Array)
      expect(body["data"].length).to eq(1)
      expect(body["data"][0]["order_count"]).to eq(1)
    end

    it "returns summary with averages" do
      get :index, params: { start_date: Date.current.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]).to include(
        "total_orders",
        "overall_average_minutes",
        "best_day",
        "worst_day"
      )
    end

    it "calculates average minutes correctly" do
      get :index, params: { start_date: Date.current.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]["overall_average_minutes"]).to eq(30.0)
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      create(:order, shop: other_shop, status: :delivered,
             left_for_delivery_at: 2.hours.ago, delivered_at: Time.current,
             created_at: Time.current)

      get :index, params: { start_date: Date.current.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]["total_orders"]).to eq(1)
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
