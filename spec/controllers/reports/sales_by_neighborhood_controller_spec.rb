require "rails_helper"

RSpec.describe Reports::SalesByNeighborhoodController, type: :controller do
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
      order1 = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
      order2 = create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-15", status: :delivered)

      OrderAddress.create!(order: order1, neighborhood: "Centro", address: "Rua A")
      OrderAddress.create!(order: order2, neighborhood: "Jardins", address: "Rua B")
    end

    it "returns success" do
      get :index, params: { start_date: start_date, end_date: end_date }

      expect(response).to have_http_status(:ok)
    end

    it "returns neighborhood data" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["data"].length).to eq(2)
    end

    it "returns summary" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]["total_neighborhoods"]).to eq(2)
    end

    it "excludes orders from other shops" do
      other_shop = create(:shop)
      other_order = create(:order, shop: other_shop, total_price: 9999.0, paid_at: "2026-02-10", status: :delivered)
      OrderAddress.create!(order: other_order, neighborhood: "Outro", address: "Rua X")

      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      neighborhoods = body["data"].map { |d| d["neighborhood"] }
      expect(neighborhoods).not_to include("Outro")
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
