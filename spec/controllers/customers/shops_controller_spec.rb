require "rails_helper"

RSpec.describe Customers::ShopsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer) }

  def customer_auth_token
    Auth::Jwt::EncodeToken.call(customer: customer).token
  end

  describe "GET #index" do
    it "returns approved shops without authentication" do
      shop # ensure it exists
      create(:shop, approved: false)

      get :index

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      slugs = body["data"].map { |d| d["id"] }
      expect(slugs).to include(shop.slug)
    end

    it "does not require authentication" do
      get :index
      expect(response).not_to have_http_status(:unauthorized)
    end
  end

  describe "GET #show" do
    context "when shop exists and is approved" do
      it "returns the shop" do
        get :show, params: { id: shop.slug }

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body["data"]).to be_present
      end
    end

    context "when shop is not approved" do
      let(:unapproved_shop) { create(:shop, approved: false) }

      it "returns 403 forbidden" do
        get :show, params: { id: unapproved_shop.slug }

        expect(response).to have_http_status(:forbidden)
        body = JSON.parse(response.body)
        expect(body["code"]).to eq("shop_not_approved")
      end
    end

    it "does not require authentication" do
      get :show, params: { id: shop.slug }
      expect(response).not_to have_http_status(:unauthorized)
    end
  end

  describe "POST #delivery_quote" do
    before { shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0) }

    context "when the quote succeeds" do
      before do
        allow(Shops::Interactors::QuoteDeliveryFee).to receive(:call).and_return(
          double(success?: true, delivery_fee: 11.4, distance_km: 3.2, deliverable: true, latitude: -23.56, longitude: -46.64, resolved_address: nil)
        )
      end

      it "returns 200 with the quote" do
        post :delivery_quote, params: { id: shop.slug, address: "Rua X, 1" }

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body["delivery_fee"]).to eq(11.4)
        expect(body["distance_km"]).to eq(3.2)
        expect(body["deliverable"]).to be true
      end

      it "does not require authentication" do
        post :delivery_quote, params: { id: shop.slug, address: "Rua X, 1" }
        expect(response).not_to have_http_status(:unauthorized)
      end
    end

    context "when the quote fails" do
      before do
        allow(Shops::Interactors::QuoteDeliveryFee).to receive(:call).and_return(
          double(success?: false, error: "Não foi possível localizar esse endereço.")
        )
      end

      it "returns 422 with the error" do
        post :delivery_quote, params: { id: shop.slug, address: "endereço inexistente" }
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    context "when the shop does not exist" do
      it "returns 404" do
        post :delivery_quote, params: { id: "loja-inexistente", address: "Rua X, 1" }
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
