require "rails_helper"

RSpec.describe Reports::WeeklySummaryController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    let(:monday) { Date.current.beginning_of_week(:monday) }

    before do
      create(:order, shop: shop, total_price: 100.0, paid_at: monday.beginning_of_day + 10.hours, status: :delivered)
      create(:order, shop: shop, total_price: 200.0, paid_at: monday.beginning_of_day + 14.hours, status: :delivered)
    end

    it "returns success" do
      get :index

      expect(response).to have_http_status(:ok)
    end

    it "returns current_week data" do
      get :index

      body = JSON.parse(response.body)
      expect(body["current_week"]).to include(
        "start_date",
        "end_date",
        "total_revenue",
        "total_orders",
        "average_ticket",
        "best_day",
        "top_product"
      )
    end

    it "returns previous_week data" do
      get :index

      body = JSON.parse(response.body)
      expect(body["previous_week"]).to include(
        "start_date",
        "end_date",
        "total_revenue",
        "total_orders",
        "average_ticket"
      )
    end

    it "returns comparison data" do
      get :index

      body = JSON.parse(response.body)
      expect(body["comparison"]).to include(
        "revenue_variation",
        "orders_variation",
        "ticket_variation"
      )
    end

    it "returns correct revenue for current week" do
      get :index

      body = JSON.parse(response.body)
      expect(body["current_week"]["total_revenue"]).to eq(300.0)
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      create(:order, shop: other_shop, total_price: 9999.0, paid_at: monday.beginning_of_day + 10.hours, status: :delivered)

      get :index

      body = JSON.parse(response.body)
      expect(body["current_week"]["total_revenue"]).to eq(300.0)
    end
  end

  describe "GET #index without authentication" do
    it "returns unauthorized" do
      request.headers["Authorization"] = nil

      get :index

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
