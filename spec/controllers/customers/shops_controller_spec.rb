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

    it "trata loja bloqueada como indisponível, sem mostrar o motivo" do
      blocked = create(:shop, approved: false, blocked_at: Time.current, blocked_reason: "Segredo")

      get :show, params: { id: blocked.slug }

      expect(response).to have_http_status(:forbidden)
      expect(response.body).not_to include("Segredo")
    end

    it "does not require authentication" do
      get :show, params: { id: shop.slug }
      expect(response).not_to have_http_status(:unauthorized)
    end
  end
end
