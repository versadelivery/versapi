require "rails_helper"

RSpec.describe ShopScheduleConfigsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #show" do
    it "returns the shop schedule config" do
      get :show
      expect(response).to have_http_status(:ok)
    end

    it "creates schedule config if not exists" do
      expect { get :show }.to change { shop.reload.shop_schedule_config.present? }.from(false).to(true)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :show
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "PUT #update" do
    it "updates the schedule config" do
      allow(ShopScheduleConfigs::Interactors::Update).to receive(:call).and_return(
        double(success?: true, shop_schedule_config: shop.create_shop_schedule_config)
      )

      put :update, params: {
        shop_schedule_config: {
          monday_active: true,
          monday_open: "08:00",
          monday_close: "18:00"
        }
      }

      expect(response).to have_http_status(:ok)
    end

    it "returns 422 on failure" do
      allow(ShopScheduleConfigs::Interactors::Update).to receive(:call).and_return(
        double(success?: false, error: "Update failed")
      )

      put :update, params: {
        shop_schedule_config: {
          monday_active: true
        }
      }

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      put :update, params: { shop_schedule_config: { monday_active: true } }
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
