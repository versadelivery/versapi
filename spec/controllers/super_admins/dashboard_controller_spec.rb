require "rails_helper"

RSpec.describe SuperAdmins::DashboardController, type: :controller do
  before do
    request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(super_admin: create(:super_admin)).token}"
  end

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

    it "não conta loja bloqueada como pendente" do
      request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(super_admin: create(:super_admin)).token}"
      create(:shop, approved: false)
      create(:shop, approved: false, blocked_at: Time.current)

      get :show

      expect(JSON.parse(response.body).dig("shops", "pending_approval")).to eq(1)
    end
  end
end
