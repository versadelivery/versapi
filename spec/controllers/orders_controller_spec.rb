require "rails_helper"

RSpec.describe OrdersController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  def auth_token
    Auth::Jwt::EncodeToken.call(user: user).token
  end

  describe "GET #index" do
    before { request.headers["Authorization"] = "Bearer #{auth_token}" }

    it "returns only the current shop's orders" do
      create(:order, shop: shop)
      other_shop = create(:shop, approved: true)
      create(:order, shop: other_shop)

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.length).to eq(1)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :index
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "GET #show" do
    let(:order) { create(:order, shop: shop) }

    context "when authenticated" do
      before { request.headers["Authorization"] = "Bearer #{auth_token}" }

      it "returns order from the current shop" do
        get :show, params: { id: order.id }
        expect(response).to have_http_status(:ok)
      end

      it "returns 404 for order from another shop" do
        other_shop = create(:shop, approved: true)
        other_order = create(:order, shop: other_shop)
        get :show, params: { id: other_order.id }
        expect(response).to have_http_status(:not_found)
      end
    end

    context "without authentication (public)" do
      it "returns the order" do
        get :show, params: { id: order.id }
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "POST #create" do
    context "when authenticated as shop user" do
      before { request.headers["Authorization"] = "Bearer #{auth_token}" }

      it "returns 422 when organizer fails" do
        allow(Orders::Organizers::Create).to receive(:call).and_return(
          double(success?: false, error: "Loja fechada")
        )
        post :create, params: { order: { payment_method: "cash" } }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to eq("Loja fechada")
      end

      it "returns 201 when organizer succeeds" do
        order = create(:order, shop: shop)
        allow(Orders::Organizers::Create).to receive(:call).and_return(
          double(success?: true, order: order)
        )
        post :create, params: { order: { payment_method: "cash" } }
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)["order_id"]).to eq(order.id)
      end

      it "permits latitude/longitude on the address (per_km delivery's confirmed pin)" do
        allow(Orders::Organizers::Create).to receive(:call).and_return(
          double(success?: true, order: create(:order, shop: shop))
        )

        post :create, params: { order: { payment_method: "cash", address: { address: "Rua X, 1", latitude: "-3.68", longitude: "-39.57" } } }

        expect(Orders::Organizers::Create).to have_received(:call) do |args|
          expect(args[:params][:address][:latitude]).to eq("-3.68")
          expect(args[:params][:address][:longitude]).to eq("-39.57")
        end
      end
    end
  end

  describe "PUT #update" do
    before { request.headers["Authorization"] = "Bearer #{auth_token}" }
    let(:order) { create(:order, shop: shop, status: :received) }

    it "returns 404 for an order from another shop" do
      other_shop = create(:shop, approved: true)
      other_order = create(:order, shop: other_shop)
      put :update, params: { id: other_order.id, order: { status: "accepted" } }
      expect(response).to have_http_status(:not_found)
    end

    it "returns 200 on successful update" do
      put :update, params: { id: order.id, order: { payment_method: "debit" } }
      expect(response).to have_http_status(:ok)
    end
  end
end
