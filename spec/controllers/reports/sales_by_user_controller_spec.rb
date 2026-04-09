require "rails_helper"

RSpec.describe Reports::SalesByUserController, type: :controller do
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
      create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered, created_by_user: user)
      create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-15", status: :delivered, created_by_user: user)
    end

    it "returns success" do
      get :index, params: { start_date: start_date, end_date: end_date }

      expect(response).to have_http_status(:ok)
    end

    it "returns sales data grouped by user" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["data"]).to be_present
      expect(body["data"].first["user_name"]).to eq(user.name)
      expect(body["data"].first["order_count"]).to eq(2)
      expect(body["data"].first["revenue"]).to eq(300.0)
    end

    it "returns summary" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]).to be_present
      expect(body["summary"]["total_orders"]).to eq(2)
      expect(body["summary"]["total_revenue"]).to eq(300.0)
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      other_user = create(:user, shop: other_shop)
      create(:order, shop: other_shop, total_price: 9999.0, paid_at: "2026-02-10", status: :delivered, created_by_user: other_user)

      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      names = body["data"].map { |d| d["user_name"] }
      expect(names).not_to include(other_user.name)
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
