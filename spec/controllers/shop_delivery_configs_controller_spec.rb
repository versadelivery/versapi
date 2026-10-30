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

  describe "order type availability" do
    let(:config) { shop.shop_delivery_config }

    def attributes
      JSON.parse(response.body).dig("data", "attributes")
    end

    it "exposes both flags on, by default" do
      get :show

      expect(attributes).to include("accepts_delivery" => true, "accepts_pickup" => true)
    end

    it "turns delivery off without touching the other settings" do
      config.update!(delivery_fee_kind: :fixed, amount: 7.5, minimum_order_value: 20)

      put :update, params: { shop_delivery_config: { accepts_delivery: false } }

      expect(response).to have_http_status(:ok)
      expect(attributes).to include("accepts_delivery" => false, "accepts_pickup" => true,
                                    "delivery_fee_kind" => "fixed", "amount" => 7.5)
      expect(config.reload).to have_attributes(accepts_delivery: false, accepts_pickup: true, minimum_order_value: 20)
    end

    it "turns pickup off and back on" do
      put :update, params: { shop_delivery_config: { accepts_pickup: false } }
      expect(config.reload.accepts_pickup).to be false

      put :update, params: { shop_delivery_config: { accepts_pickup: true } }
      expect(response).to have_http_status(:ok)
      expect(config.reload.accepts_pickup).to be true
    end

    it "keeps the flags when other settings are saved without them" do
      config.update!(accepts_delivery: false)

      put :update, params: { shop_delivery_config: { delivery_fee_kind: "fixed", amount: 9 } }

      expect(response).to have_http_status(:ok)
      expect(config.reload).to have_attributes(accepts_delivery: false, amount: 9)
    end

    it "refuses to turn both off in one request" do
      put :update, params: { shop_delivery_config: { accepts_delivery: false, accepts_pickup: false } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to eq("Deixe pelo menos uma opção ligada: entrega ou retirada")
      expect(config.reload).to have_attributes(accepts_delivery: true, accepts_pickup: true)
    end

    it "refuses to turn the last one off" do
      config.update!(accepts_pickup: false)

      put :update, params: { shop_delivery_config: { accepts_delivery: false } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(config.reload.accepts_delivery).to be true
    end

    it "accepts the flags sent as strings" do
      put :update, params: { shop_delivery_config: { accepts_delivery: "false" } }

      expect(config.reload.accepts_delivery).to be false
    end
  end
end
