require "rails_helper"

RSpec.describe Reports::MonthlyRevenueController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    before do
      create(:order, shop: shop, total_price: 100.0, paid_at: 1.month.ago, status: :delivered)
      create(:order, shop: shop, total_price: 200.0, paid_at: Time.current, status: :delivered)
    end

    it "returns success" do
      get :index

      expect(response).to have_http_status(:ok)
    end

    it "returns data array with monthly revenue" do
      get :index

      body = JSON.parse(response.body)
      expect(body["data"]).to be_an(Array)
      expect(body["data"].length).to eq(12)
    end

    it "returns summary with totals" do
      get :index

      body = JSON.parse(response.body)
      expect(body["summary"]).to include(
        "total_revenue",
        "average_monthly",
        "best_month",
        "current_month"
      )
    end

    it "accepts months param" do
      get :index, params: { months: 6 }

      body = JSON.parse(response.body)
      expect(body["data"].length).to eq(6)
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      create(:order, shop: other_shop, total_price: 9999.0, paid_at: Time.current, status: :delivered)

      get :index, params: { months: 1 }

      body = JSON.parse(response.body)
      current_month = body["data"].last
      expect(current_month["revenue"]).to eq(200.0)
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
