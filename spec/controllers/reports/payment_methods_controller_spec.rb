require "rails_helper"

RSpec.describe Reports::PaymentMethodsController, type: :controller do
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
      create(:order, shop: shop, total_price: 100.0, payment_method: :cash, paid_at: "2026-02-10", status: :delivered)
      create(:order, shop: shop, total_price: 200.0, payment_method: :credit, paid_at: "2026-02-12", status: :delivered)
      create(:order, shop: shop, total_price: 150.0, payment_method: :debit, paid_at: "2026-02-15", status: :delivered)
    end

    it "returns success" do
      get :index, params: { start_date: start_date, end_date: end_date }

      expect(response).to have_http_status(:ok)
    end

    it "returns payment methods data" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["data"].length).to eq(3)
    end

    it "includes labels and colors" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      cash = body["data"].find { |d| d["key"] == "cash" }
      expect(cash["label"]).to eq("Dinheiro")
      expect(cash["color"]).to eq("#22c55e")
    end

    it "returns summary" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]["total_orders"]).to eq(3)
      expect(body["summary"]["total_revenue"]).to eq(450.0)
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      create(:order, shop: other_shop, total_price: 9999.0, payment_method: :cash, paid_at: "2026-02-10", status: :delivered)

      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]["total_revenue"]).to eq(450.0)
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
