require "rails_helper"

RSpec.describe ShopBillingConfigsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #show" do
    context "when billing config exists" do
      before do
        ShopBillingConfig.create!(
          shop: shop,
          document: "11.222.333/0001-81",
          billing_email: "billing@example.com",
          billing_active: true
        )
      end

      it "returns the billing config" do
        get :show
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body["data"]).to be_present
      end
    end

    context "when billing config does not exist" do
      it "returns data: nil" do
        get :show
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body["data"]).to be_nil
      end
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :show
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "PUT #update" do
    context "with valid params" do
      it "creates billing config when none exists" do
        put :update, params: {
          shop_billing_config: {
            document: "11.222.333/0001-81",
            billing_email: "billing@example.com",
            billing_active: true
          }
        }
        expect(response).to have_http_status(:ok)
        expect(shop.reload.shop_billing_config).to be_present
      end

      it "accepts CPF as billing document" do
        put :update, params: {
          shop_billing_config: {
            document: "529.982.247-25",
            billing_email: "billing@example.com",
            billing_active: true
          }
        }

        expect(response).to have_http_status(:ok)
        expect(shop.reload.shop_billing_config.document).to eq("529.982.247-25")
      end

      it "updates existing billing config" do
        ShopBillingConfig.create!(
          shop: shop,
          document: "11.222.333/0001-81",
          billing_email: "billing@example.com"
        )

        put :update, params: {
          shop_billing_config: {
            document: "11.222.333/0001-81",
            billing_email: "new@example.com",
            billing_active: false
          }
        }

        expect(response).to have_http_status(:ok)
        expect(shop.reload.shop_billing_config.billing_email).to eq("new@example.com")
      end
    end

    context "with invalid params" do
      it "returns 422 on validation failure" do
        put :update, params: {
          shop_billing_config: {
            document: "invalid-document",
            billing_email: "not-an-email"
          }
        }
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      put :update, params: { shop_billing_config: { billing_email: "test@example.com" } }
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
