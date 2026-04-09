require "rails_helper"

RSpec.describe Reports::DiscountedOrdersController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    let(:coupon) { create(:coupon, shop: shop, code: "DESC10") }

    before do
      create(:order, shop: shop, total_items_price: 100.0, discount_amount: 10.0,
             total_price: 90.0, paid_at: Time.current, status: :delivered, coupon: coupon)
      create(:order, shop: shop, total_items_price: 200.0, discount_amount: 0.0,
             total_price: 200.0, paid_at: Time.current, status: :delivered)
    end

    it "returns success" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      expect(response).to have_http_status(:ok)
    end

    it "returns only discounted orders" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["orders"].length).to eq(1)
      expect(body["orders"][0]["discount_amount"]).to eq(10.0)
    end

    it "returns summary with discount metrics" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]).to include(
        "total_discounted_orders",
        "total_discount",
        "average_discount",
        "discount_percentage"
      )
    end

    it "returns discount_percentage correctly" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]["discount_percentage"]).to eq(50.0)
    end

    it "includes coupon code" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["orders"][0]["coupon_code"]).to eq("DESC10")
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      create(:order, shop: other_shop, discount_amount: 50.0, total_price: 50.0, paid_at: Time.current, status: :delivered)

      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["orders"].length).to eq(1)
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
