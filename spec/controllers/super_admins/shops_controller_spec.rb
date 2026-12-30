require "rails_helper"

RSpec.describe SuperAdmins::ShopsController, type: :controller do
  let(:super_admin) { create(:super_admin, email: "admin@versa.com", password: "password123") }
  let(:super_admin_token) { Auth::Jwt::EncodeToken.call(super_admin: super_admin).token }

  before do
    request.headers["Authorization"] = "Bearer #{super_admin_token}"
  end

  describe "GET #index" do
    it "returns all shops" do
      create(:shop)
      create(:shop)

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.length).to be >= 2
    end
  end

  describe "POST #approve" do
    let!(:shop) { create(:shop, approved: false) }

    it "approves the shop" do
      allow(ActionCable.server).to receive(:broadcast)
      allow(ShopMailer).to receive_message_chain(:approved, :deliver_later)

      post :approve, params: { id: shop.id }

      expect(response).to have_http_status(:ok)
      expect(shop.reload.approved).to be true
      expect(shop.reload.approved_at).to be_present
    end
  end

  describe "POST #disapprove" do
    let!(:shop) { create(:shop, approved: true) }

    it "disapproves the shop" do
      allow(ActionCable.server).to receive(:broadcast)

      post :disapprove, params: { id: shop.id }

      expect(response).to have_http_status(:ok)
      expect(shop.reload.approved).to be false
    end
  end

  describe "loja bloqueada" do
    let!(:shop) { create(:shop, approved: false, blocked_at: Time.current, blocked_reason: "Teste") }

    it "não aprova nem desativa, sem e-mail e sem aviso" do
      expect(ActionCable.server).not_to receive(:broadcast)
      expect(ShopMailer).not_to receive(:approved)

      post :approve, params: { id: shop.id }
      expect(response).to have_http_status(:unprocessable_entity)
      post :disapprove, params: { id: shop.id }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(shop.reload).to have_attributes(approved: false, blocked_reason: "Teste")
    end
  end

  describe "POST #impersonate" do
    let!(:shop) { create(:shop, approved: true) }
    let!(:owner) { create(:user, shop: shop, role: :owner) }

    it "returns a user token for the shop owner" do
      post :impersonate, params: { id: shop.id }

      expect(response).to have_http_status(:ok)
      decoded = JWT.decode(JSON.parse(response.body)["token"], ENV["JWT_SECRET"], true, { algorithm: "HS256" }).first

      expect(decoded["user_id"]).to eq(owner.id)
      expect(decoded["impersonated_by_super_admin_id"]).to eq(super_admin.id)
    end

    it "returns not found when the owner does not exist" do
      owner.destroy!

      post :impersonate, params: { id: shop.id }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "authentication" do
    context "when token is missing" do
      before do
        request.headers.delete("Authorization")
      end

      it "returns unauthorized" do
        get :index

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
