require "rails_helper"

RSpec.describe MonthlyChargesController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns monthly charges for the current shop" do
      shop.monthly_charges.create!(
        reference_month: 1, reference_year: 2024,
        charge_amount: 99.0, monthly_revenue: 5000.0,
        due_date: 1.month.from_now, status: :pending, billing_tier: :tier_59
      )
      get :index
      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.length).to eq(1)
    end

    it "formats tier_description with a Brazilian decimal price" do
      shop.monthly_charges.create!(
        reference_month: 1, reference_year: 2024,
        charge_amount: 59.0, monthly_revenue: 5000.0,
        due_date: 1.month.from_now, status: :pending, billing_tier: :tier_59
      )
      get :index
      description = JSON.parse(response.body)["data"].first["attributes"]["tier_description"]
      expect(description).to eq("Azul - R$ 69,00/mês")
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :index
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "GET #show" do
    let!(:charge) do
      shop.monthly_charges.create!(
        reference_month: 1, reference_year: 2024,
        charge_amount: 99.0, monthly_revenue: 5000.0,
        due_date: 1.month.from_now, status: :pending, billing_tier: :tier_59
      )
    end

    it "returns the monthly charge" do
      get :show, params: { id: charge.id }
      expect(response).to have_http_status(:ok)
    end

    it "returns 404 for non-existent charge" do
      get :show, params: { id: 999999 }
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET #current" do
    it "returns empty when no charges" do
      get :current
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]).to be_nil
    end

    it "returns most recent charge" do
      shop.monthly_charges.create!(
        reference_month: 1, reference_year: 2024,
        charge_amount: 99.0, monthly_revenue: 5000.0,
        due_date: 1.month.from_now, status: :pending, billing_tier: :tier_59
      )
      get :current
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]).to be_present
    end
  end

  describe "GET #summary" do
    it "returns billing summary" do
      get :summary
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body).to include("total_charges", "pending_charges", "is_delinquent")
    end

    it "returns total_pending_amount as a number, not a string" do
      shop.monthly_charges.create!(
        reference_month: 1, reference_year: 2024,
        charge_amount: 59.0, monthly_revenue: 5000.0,
        due_date: 1.month.from_now, status: :pending, billing_tier: :tier_59
      )
      get :summary
      expect(JSON.parse(response.body)["total_pending_amount"]).to eq(59.0)
    end
  end
end
