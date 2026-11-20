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
        expect(body.keys).to match_array(%w[items summary period payment_methods payment_groups])
        expect(body["items"].first["payments"].first).to include("method" => "manual_pix", "label" => "PIX Direto")
      end

      it "filters by payment_method and returns payment_methods" do
        get :index, params: { date: Date.current.to_s, payment_method: "cash" }
        body = JSON.parse(response.body)
        expect(body["items"]).to eq([])
        expect(body["period"]["payment_method"]).to eq("cash")
        expect(body["payment_methods"].find { |m| m["method"] == "pix" }["order_count"]).to eq(1)
      end

      it "422 with invalid payment_method" do
        get :index, params: { date: Date.current.to_s, payment_method: "bitcoin" }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to eq("Forma de pagamento inválida")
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
