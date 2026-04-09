require "rails_helper"

RSpec.describe Reports::CustomerAcquisitionController, type: :controller do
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
      new_customer = create(:customer)
      returning_customer = create(:customer)

      # Returning: first order before period
      create(:order, shop: shop, customer: returning_customer, total_price: 50.0, paid_at: "2026-01-15", status: :delivered)
      create(:order, shop: shop, customer: returning_customer, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)

      # New: first order in period
      create(:order, shop: shop, customer: new_customer, total_price: 200.0, paid_at: "2026-02-15", status: :delivered)
    end

    it "returns success" do
      get :index, params: { start_date: start_date, end_date: end_date }

      expect(response).to have_http_status(:ok)
    end

    it "returns summary with new customers" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]["new_customers"]).to eq(1)
      expect(body["summary"]["returning_customers"]).to eq(1)
    end

    it "returns daily breakdown" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["breakdown"].length).to eq(28)
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      other_customer = create(:customer)
      create(:order, shop: other_shop, customer: other_customer, total_price: 9999.0, paid_at: "2026-02-10", status: :delivered)

      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]["new_customers"]).to eq(1)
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
