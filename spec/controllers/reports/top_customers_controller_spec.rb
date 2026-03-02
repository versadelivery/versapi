require "rails_helper"

RSpec.describe Reports::TopCustomersController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    let(:start_date) { "2026-02-01" }
    let(:end_date) { "2026-02-28" }

    let!(:customer) { create(:customer) }

    before do
      create(:order, shop: shop, customer: customer, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
      create(:order, shop: shop, customer: customer, total_price: 200.0, paid_at: "2026-02-15", status: :delivered)

      create(:order, shop: shop, customer: nil, customer_name: "Maria PDV", customer_phone: "11888880001",
             total_price: 80.0, paid_at: "2026-02-18", status: :delivered)
    end

    it "returns success" do
      get :index, params: { start_date: start_date, end_date: end_date }

      expect(response).to have_http_status(:ok)
    end

    it "returns customers data" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["customers"].length).to eq(2)
    end

    it "returns summary" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]["total_unique_customers"]).to eq(2)
      expect(body["summary"]["total_revenue"]).to eq(380.0)
    end

    it "includes both registered and manual customers" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      names = body["customers"].map { |c| c["name"] }
      expect(names).to include(customer.name, "Maria PDV")
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      other_customer = create(:customer)
      create(:order, shop: other_shop, customer: other_customer, total_price: 9999.0, paid_at: "2026-02-10", status: :delivered)

      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]["total_revenue"]).to eq(380.0)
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
