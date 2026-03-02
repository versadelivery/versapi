require "rails_helper"

RSpec.describe Reports::AverageTicketController, type: :controller do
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
    end

    it "returns success" do
      get :index, params: { start_date: start_date, end_date: end_date }

      expect(response).to have_http_status(:ok)
    end

    it "returns summary with average ticket" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]["total_orders"]).to eq(2)
      expect(body["summary"]["gross_revenue"]).to eq(300.0)
      expect(body["summary"]["average_ticket"]).to eq(150.0)
    end

    it "returns daily breakdown by default" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["breakdown"].length).to eq(28)
    end

    it "accepts granularity parameter" do
      get :index, params: { start_date: start_date, end_date: end_date, granularity: "weekly" }

      body = JSON.parse(response.body)
      expect(body["breakdown"]).to be_present
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      create(:order, shop: other_shop, total_price: 9999.0, paid_at: "2026-02-10", status: :delivered)

      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]["gross_revenue"]).to eq(300.0)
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
