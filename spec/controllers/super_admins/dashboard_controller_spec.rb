require "rails_helper"

RSpec.describe SuperAdmins::DashboardController, type: :controller do
  describe "GET #show" do
    it "returns dashboard stats" do
      get :show

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body).to include("shops", "billing", "orders")
      expect(body["shops"]).to include("total", "pending_approval", "approved")
      expect(body["billing"]).to include("current_month", "total_unpaid_amount")
      expect(body["orders"]).to include("today_count", "this_month_count")
    end
  end
end
