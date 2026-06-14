require "rails_helper"

RSpec.describe ShopDeliveryConfigsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
    # Configs are created by Shops::Organizers::Create, but in tests we need to create them manually
    ShopDeliveryConfig.create!(shop: shop, delivery_fee_kind: :to_be_agreed) unless shop.shop_delivery_config
  end

  describe "GET #show" do
    it "returns delivery config for current shop" do
      get :show
      expect(response).to have_http_status(:ok)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :show
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "PUT #update" do
    it "updates the delivery config" do
      put :update, params: {
        shop_delivery_config: {
          delivery_fee_kind: "fixed",
          amount: 5.0
        }
      }
      expect(response).to have_http_status(:ok)
    end

    it "returns 422 on failure" do
      allow(ShopDeliveryConfigs::Interactors::Update).to receive(:call).and_return(
        double(success?: false, error: "Invalid config")
      )
      put :update, params: {
        shop_delivery_config: { delivery_fee_kind: "fixed" }
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
