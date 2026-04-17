require "rails_helper"

RSpec.describe ShopPaymentConfigsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
    # NOTE: BUG - ShopPaymentConfigs::Interactors::Update calls update! on nil if no config exists
    # Configs are created by Shops::Organizers::Create in production
    ShopPaymentConfig.create!(shop: shop) unless shop.shop_payment_config
  end

  describe "GET #show" do
    it "returns payment config for current shop" do
      get :show
      expect(response).to have_http_status(:ok)
    end
  end

  describe "PUT #update" do
    it "updates the payment config" do
      put :update, params: {
        shop_payment_config: { cash: true, debit: true }
      }
      expect(response).to have_http_status(:ok)
    end
  end
end
