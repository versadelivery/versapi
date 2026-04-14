require "rails_helper"

RSpec.describe Reports::ItemModificationsController, type: :controller do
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
      group = create(:catalog_group, shop: shop)
      catalog_item = create(:catalog_item, catalog_group: group, name: "Coca-Cola")
      order = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
      order_item = create(:order_item, order: order, catalog_item: catalog_item, name: "Coca-Cola", quantity: 3, price: 10.0, total_price: 30.0)

      Audited::Audit.create!(
        auditable: order_item,
        associated: order,
        user: user,
        action: "update",
        audited_changes: { "quantity" => [ 3, 2 ] },
        version: 1,
        created_at: "2026-02-15 10:00:00"
      )
    end

    it "returns success" do
      get :index, params: { start_date: start_date, end_date: end_date }

      expect(response).to have_http_status(:ok)
    end

    it "returns modifications data" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["modifications"]).to be_present
      expect(body["modifications"].first["action"]).to eq("update")
      expect(body["modifications"].first["user_name"]).to eq(user.name)
    end

    it "returns summary" do
      get :index, params: { start_date: start_date, end_date: end_date }

      body = JSON.parse(response.body)
      expect(body["summary"]).to be_present
      expect(body["summary"]["total_modifications"]).to eq(1)
      expect(body["summary"]["total_updates"]).to eq(1)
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
