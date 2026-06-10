require "rails_helper"

RSpec.describe SuperAdmins::SessionsController, type: :controller do
  let!(:super_admin) { create(:super_admin, email: "admin@versa.com", password: "password123") }

  describe "POST #login" do
    context "when credentials are valid" do
      it "returns super_admin data and token" do
        post :login, params: { email: "admin@versa.com", password: "password123" }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body["token"]).to be_present
        expect(body["data"]).to be_present
        expect(body["data"]["id"]).to eq(super_admin.id.to_s)
      end
    end

    context "when super admin does not exist" do
      it "returns 422 with error" do
        post :login, params: { email: "notfound@versa.com", password: "password123" }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to be_present
      end
    end

    context "when password is incorrect" do
      it "returns 422 with error" do
        post :login, params: { email: "admin@versa.com", password: "wrongpassword" }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to be_present
      end
    end
  end
end
