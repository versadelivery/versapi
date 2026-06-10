require "rails_helper"

RSpec.describe ShopOrderFlowConfigsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #show" do
    it "returns the shop order flow config" do
      get :show
      expect(response).to have_http_status(:ok)
    end

    it "creates config if not exists" do
      expect { get :show }.to change { shop.reload.shop_order_flow_config.present? }.from(false).to(true)
    end

    it "returns existing config if present" do
      config = create(:shop_order_flow_config, shop: shop)
      get :show
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["data"]["id"].to_i).to eq(config.id)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :show
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "PUT #update" do
    it "updates the order flow config" do
      config = create(:shop_order_flow_config, shop: shop)
      allow(ShopOrderFlowConfigs::Interactors::Update).to receive(:call).and_return(
        double(success?: true, shop_order_flow_config: config)
      )

      put :update, params: {
        shop_order_flow_config: {
          statuses: [ "received", "accepted" ]
        }
      }

      expect(response).to have_http_status(:ok)
    end

    it "returns 422 on failure" do
      allow(ShopOrderFlowConfigs::Interactors::Update).to receive(:call).and_return(
        double(success?: false, error: "Update failed")
      )

      put :update, params: {
        shop_order_flow_config: {
          statuses: [ "received" ]
        }
      }

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      put :update, params: { shop_order_flow_config: { statuses: [] } }
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
