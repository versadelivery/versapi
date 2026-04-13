require "rails_helper"

RSpec.describe ShopFiscalConfigsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #show" do
    context "when config does not exist yet" do
      it "creates and returns a default config" do
        get :show
        expect(response).to have_http_status(:ok)
        data = JSON.parse(response.body)["data"]
        expect(data["attributes"]["enabled"]).to be false
        expect(data["attributes"]["ncm_default"]).to eq("21069090")
      end
    end

    context "when config already exists" do
      before { create(:shop_fiscal_config, shop: shop, enabled: true) }

      it "returns existing config" do
        get :show
        expect(response).to have_http_status(:ok)
        data = JSON.parse(response.body)["data"]
        expect(data["attributes"]["enabled"]).to be true
      end
    end

    it "does not expose api_token in response" do
      create(:shop_fiscal_config, shop: shop, api_token: "secret_token")
      get :show
      body = response.body
      expect(body).not_to include("secret_token")
      expect(body).not_to include("api_token")
    end
  end

  describe "PUT #update" do
    it "updates and returns the config" do
      put :update, params: { enabled: true, company_id: "cmp_123", ncm_default: "21069090" }
      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data["attributes"]["enabled"]).to be true
      expect(data["attributes"]["company_id"]).to eq("cmp_123")
    end

    it "persists api_token even though it is not serialized" do
      put :update, params: { api_token: "my_secret_key" }
      config = shop.reload.shop_fiscal_config
      expect(config.api_token).to eq("my_secret_key")
    end

    it "persists webhook_hmac even though it is not serialized" do
      put :update, params: { webhook_hmac: "whsec_test_value" }
      config = shop.reload.shop_fiscal_config
      expect(config.webhook_hmac).to eq("whsec_test_value")
    end

    it "persists webhook_hmac when body is JSON like axios (valor com 'secreta' no texto)" do
      secret = "chave-secreta-para-teste-nfe-123"
      put :update, params: { webhook_hmac: secret, enabled: true }, as: :json
      expect(response).to have_http_status(:ok)
      expect(shop.reload.shop_fiscal_config.webhook_hmac).to eq(secret)
      data = JSON.parse(response.body)["data"]
      expect(data["attributes"]["webhook_hmac_set"]).to be true
    end
  end
end
