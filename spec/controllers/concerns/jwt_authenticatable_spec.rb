require "rails_helper"

RSpec.describe UserAuthenticatable do
  controller(ApplicationController) do
    def index
      render json: { message: "Success" }
    end
  end

  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:token) { Auth::Jwt::EncodeToken.call(user: user).token }

  before do
    routes.draw do
      resources :anonymous, only: [ :index ]
    end
  end

  describe "authentication" do
    context "when token is valid" do
      before do
        request.headers["Authorization"] = "Bearer #{token}"
      end

      it "authenticates the request" do
        get :index
        expect(response).to have_http_status(:ok)
        expect(controller.current_user).to eq(user)
        expect(controller.current_shop).to eq(shop)
      end
    end

    context "when shop is not approved but token is impersonated" do
      let(:unapproved_shop) { create(:shop, approved: false) }
      let(:unapproved_user) { create(:user, shop: unapproved_shop) }
      let(:super_admin) { create(:super_admin) }
      let(:impersonation_token) do
        Auth::Jwt::EncodeToken.call(
          user: unapproved_user,
          impersonated_by_super_admin_id: super_admin.id
        ).token
      end

      before do
        request.headers["Authorization"] = "Bearer #{impersonation_token}"
      end

      it "allows access" do
        get :index

        expect(response).to have_http_status(:ok)
        expect(controller.current_user).to eq(unapproved_user)
        expect(controller.current_shop).to eq(unapproved_shop)
      end
    end

    context "when token is missing" do
      it "returns unauthorized" do
        get :index
        expect(response).to have_http_status(:unauthorized)
        expect(JSON.parse(response.body)).to include("error" => "Não autorizado")
      end
    end

    context "when token is invalid" do
      before do
        request.headers["Authorization"] = "Bearer invalid_token"
      end

      it "returns unauthorized" do
        get :index
        expect(response).to have_http_status(:unauthorized)
        expect(JSON.parse(response.body)).to include("error" => "Não autorizado")
      end
    end

    context "when token is expired" do
      let(:expired_token) do
        payload = {
          user_id: user.id,
          shop_id: shop.id,
          role: user.role,
          exp: 1.day.ago.to_i
        }
        JWT.encode(payload, ENV["JWT_SECRET"], "HS256")
      end

      before do
        request.headers["Authorization"] = "Bearer #{expired_token}"
      end

      it "returns unauthorized" do
        get :index
        expect(response).to have_http_status(:unauthorized)
        expect(JSON.parse(response.body)).to include("error" => "Não autorizado")
      end
    end
  end

  describe "helper methods" do
    before do
      request.headers["Authorization"] = "Bearer #{token}"
    end

    it "returns current user" do
      get :index
      expect(controller.current_user).to eq(user)
    end

    it "returns current shop" do
      get :index
      expect(controller.current_shop).to eq(shop)
    end
  end
end
