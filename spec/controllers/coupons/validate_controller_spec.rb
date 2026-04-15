require "rails_helper"

RSpec.describe Coupons::ValidateController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let!(:coupon) { create(:coupon, shop: shop) }

  describe "POST #create" do
    context "when validation succeeds" do
      it "returns the coupon" do
        allow(Coupons::Interactors::Validate).to receive(:call).and_return(
          double(success?: true, coupon: coupon)
        )

        post :create, params: { code: coupon.code, shop_id: shop.id }

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body["data"]).to be_present
      end
    end

    context "when validation fails" do
      it "returns 422 with error message" do
        allow(Coupons::Interactors::Validate).to receive(:call).and_return(
          double(success?: false, error: "Cupom inválido ou expirado")
        )

        post :create, params: { code: "INVALID", shop_id: shop.id }

        expect(response).to have_http_status(:unprocessable_entity)
        body = JSON.parse(response.body)
        expect(body["error"]).to eq("Cupom inválido ou expirado")
      end
    end

    it "does not require authentication" do
      allow(Coupons::Interactors::Validate).to receive(:call).and_return(
        double(success?: true, coupon: coupon)
      )

      post :create, params: { code: coupon.code, shop_id: shop.id }

      expect(response).not_to have_http_status(:unauthorized)
    end
  end
end
