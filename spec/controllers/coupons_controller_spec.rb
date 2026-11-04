require "rails_helper"

RSpec.describe CouponsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns coupons for the current shop" do
      create(:coupon, shop: shop)
      create(:coupon) # other shop

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.length).to eq(1)
    end
  end

  describe "GET #show" do
    let!(:coupon) { create(:coupon, shop: shop) }

    it "returns the coupon" do
      get :show, params: { id: coupon.id }
      expect(response).to have_http_status(:ok)
    end

    it "returns 404 for non-existent coupon" do
      get :show, params: { id: 999999 }
      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 for a coupon from another shop" do
      other = create(:coupon)
      get :show, params: { id: other.id }
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST #create" do
    it "creates a coupon" do
      expect {
        post :create, params: {
          code: "TESTE10",
          discount_type: "fixed_value",
          value: 10.0,
          minimum_order_value: 0
        }
      }.to change { shop.coupons.count }.by(1)
      expect(response).to have_http_status(:created)
    end

    it "returns 422 on failure" do
      allow(Coupons::Interactors::Create).to receive(:call).and_return(
        double(success?: false, error: "Código inválido")
      )
      post :create, params: { code: "INVALID" }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "PUT #update" do
    let!(:coupon) { create(:coupon, shop: shop, value: 10.0) }

    it "updates the coupon" do
      put :update, params: { id: coupon.id, value: 20.0 }
      expect(response).to have_http_status(:ok)
      expect(coupon.reload.value).to eq(20.0)
    end

    it "does not allow clients to set usage_count" do
      put :update, params: { id: coupon.id, usage_count: 99, value: 20.0 }
      expect(coupon.reload.usage_count).to eq(0)
    end

    it "returns 404 for a coupon from another shop" do
      other = create(:coupon, value: 10.0)
      put :update, params: { id: other.id, value: 20.0 }
      expect(response).to have_http_status(:not_found)
      expect(other.reload.value).to eq(10.0)
    end
  end

  describe "DELETE #destroy" do
    let!(:coupon) { create(:coupon, shop: shop) }

    it "destroys the coupon" do
      expect {
        delete :destroy, params: { id: coupon.id }
      }.to change { shop.coupons.count }.by(-1)
      expect(response).to have_http_status(:ok)
    end
  end
end
