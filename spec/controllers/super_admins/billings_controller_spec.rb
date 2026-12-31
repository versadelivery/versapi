require "rails_helper"

RSpec.describe SuperAdmins::BillingsController, type: :controller do
  let(:super_admin) { create(:super_admin) }

  before do
    request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(super_admin: super_admin).token}"
  end

  describe "GET #index" do
    it "returns all monthly charges" do
      shop = create(:shop)
      shop.monthly_charges.create!(
        reference_month: 1, reference_year: 2024,
        charge_amount: 59.0, monthly_revenue: 5000.0,
        due_date: 1.month.from_now, status: :pending, billing_tier: :tier_59
      )

      get :index

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]).to be_present
    end

    it "filters by status" do
      get :index, params: { status: "pending" }
      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET #summary" do
    it "returns billing summary" do
      get :summary

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body).to include(
        "total_charges",
        "pending_charges",
        "delinquent_shops_count"
      )
    end
  end

  describe "POST #generate" do
    it "enqueues billing generation job" do
      allow(Billing::GenerateMonthlyChargesJob).to receive(:perform_later)

      post :generate, params: { year: 2024, month: 1 }

      expect(response).to have_http_status(:accepted)
      expect(JSON.parse(response.body)["message"]).to be_present
      expect(Billing::GenerateMonthlyChargesJob).to have_received(:perform_later)
    end
  end
end
