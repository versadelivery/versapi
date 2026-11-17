require "rails_helper"

RSpec.describe Reports::StatementController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  describe "GET #index" do
    context "authenticated" do
      before do
        request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}"
        order = create(:order, shop: shop, payment_method: :manual_pix, status: :delivered, paid_at: Time.current, total_price: 20)
        create(:order_item, order: order, name: "Açaí", quantity: 2, price: 10, total_price: 20)
      end

      it "200 with items/summary/period" do
        get :index, params: { date: Date.current.to_s }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body.keys).to match_array(%w[items summary period])
        expect(body["items"].first["payments"].first).to include("method" => "manual_pix", "label" => "PIX Direto")
      end

      it "422 without date" do
        get :index
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to be_present
      end

      it "422 with invalid date" do
        get :index, params: { date: "nope" }
        expect(response).to have_http_status(:unprocessable_entity)
      end

      it "422 with half shift" do
        get :index, params: { date: Date.current.to_s, start_time: "08:00" }
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    context "unauthenticated" do
      it "401" do
        get :index, params: { date: Date.current.to_s }
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
