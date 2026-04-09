require "rails_helper"

RSpec.describe Reports::DeliveryFeesController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    before do
      create(:order, shop: shop, delivery_person: "João", delivery_fee: 8.0,
             total_price: 50.0, paid_at: Time.current, status: :delivered)
      create(:order, shop: shop, delivery_person: "João", delivery_fee: 10.0,
             total_price: 60.0, paid_at: Time.current, status: :delivered)
      create(:order, shop: shop, delivery_person: "Maria", delivery_fee: 12.0,
             total_price: 70.0, paid_at: Time.current, status: :delivered)
    end

    it "returns success" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      expect(response).to have_http_status(:ok)
    end

    it "returns data grouped by delivery person" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["data"]).to be_an(Array)
      expect(body["data"].length).to eq(2)
    end

    it "returns summary with delivery metrics" do
      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["summary"]).to include(
        "total_deliveries",
        "total_fees",
        "average_fee",
        "total_drivers"
      )
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      create(:order, shop: other_shop, delivery_person: "Carlos", delivery_fee: 99.0,
             total_price: 999.0, paid_at: Time.current, status: :delivered)

      get :index, params: { start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s }

      body = JSON.parse(response.body)
      expect(body["data"].length).to eq(2)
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
