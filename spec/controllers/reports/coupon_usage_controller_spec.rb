require "rails_helper"

RSpec.describe Reports::CouponUsageController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    let(:coupon) { create(:coupon, shop: shop, code: "PROMO10") }

    before do
      create(:order, shop: shop, coupon: coupon, discount_amount: 10.0,
             total_price: 90.0, paid_at: Time.current, status: :delivered)
      create(:order, shop: shop, coupon: coupon, discount_amount: 10.0,
             total_price: 40.0, paid_at: Time.current, status: :delivered)
      create(:order, shop: shop, coupon: nil, discount_amount: 0.0,
             total_price: 100.0, paid_at: Time.current, status: :delivered)
    end

    it "returns success" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      expect(response).to have_http_status(:ok)
    end

    it "returns coupons array" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["coupons"]).to be_an(Array)
      expect(body["coupons"].length).to eq(1)
    end

    it "returns coupon with usage count" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["coupons"][0]["usage_count_period"]).to eq(2)
      expect(body["coupons"][0]["code"]).to eq("PROMO10")
    end

    it "returns summary with coupon metrics" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]).to include(
        "total_coupons_used",
        "total_orders_with_coupon",
        "total_discount_given",
        "average_discount_per_order"
      )
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      other_coupon = create(:coupon, shop: other_shop, code: "OTHER")
      create(:order, shop: other_shop, coupon: other_coupon, discount_amount: 50.0,
             total_price: 50.0, paid_at: Time.current, status: :delivered)

      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["coupons"].length).to eq(1)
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
