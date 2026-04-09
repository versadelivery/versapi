require "rails_helper"

RSpec.describe Reports::SalesByPeriodController, type: :controller do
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
      create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
      create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-15", status: :delivered)
      create(:order, shop: shop, total_price: 150.0, paid_at: "2026-01-20", status: :delivered)
    end

    it "returns success" do
      get :index, params: { start_date: start_date, end_date: end_date }

      expect(response).to have_http_status(:ok)
    end

    it "returns current period data" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      current = body["data"]["current_period"]
      expect(current["start_date"]).to eq(start_date)
      expect(current["end_date"]).to eq(end_date)
      expect(current["total_orders"]).to eq(2)
      expect(current["gross_revenue"]).to eq(300.0)
      expect(current["average_ticket"]).to eq(150.0)
    end

    it "returns daily breakdown" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      breakdown = body["data"]["current_period"]["daily_breakdown"]
      expect(breakdown.length).to eq(28)
      expect(breakdown.any? { |d| d["orders"] > 0 }).to be true
    end

    it "returns previous period data" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      previous = body["data"]["previous_period"]
      expect(previous).to include("start_date", "end_date", "total_orders", "gross_revenue", "average_ticket")
    end

    it "returns comparison data" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      comparison = body["data"]["comparison"]
      expect(comparison).to include("orders_variation", "revenue_variation", "ticket_variation")
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      create(:order, shop: other_shop, total_price: 9999.0, paid_at: "2026-02-10", status: :delivered)

      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["data"]["current_period"]["gross_revenue"]).to eq(300.0)
    end

    it "returns error when start_date is missing" do
      get :index, params: { end_date: end_date }

      expect(response).to have_http_status(:unprocessable_entity)
      body = JSON.parse(response.body)
      expect(body["error"]).to be_present
    end

    it "returns error when end_date is missing" do
      get :index, params: { start_date: start_date }

      expect(response).to have_http_status(:unprocessable_entity)
      body = JSON.parse(response.body)
      expect(body["error"]).to be_present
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
