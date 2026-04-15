require "rails_helper"

RSpec.describe OrderReviewsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:customer) { create(:customer) }

  def auth_token
    Auth::Jwt::EncodeToken.call(user: user).token
  end

  describe "GET #index" do
    before { request.headers["Authorization"] = "Bearer #{auth_token}" }

    it "returns reviews for the current shop" do
      order = create(:order, shop: shop, status: :delivered, customer: customer)
      create(:order_review, order: order, shop: shop, customer: customer)

      get :index

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"]).to be_present
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :index
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "POST #create" do
    let(:order) { create(:order, shop: shop, status: :delivered, customer: customer) }

    it "creates a review without authentication (public)" do
      post :create, params: {
        order_id: order.id,
        rating: 5,
        comment: "Ótimo atendimento!"
      }
      expect(response).to have_http_status(:created)
    end

    it "returns 422 when order is not delivered" do
      pending_order = create(:order, shop: shop, status: :received)
      post :create, params: { order_id: pending_order.id, rating: 5 }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "returns 422 for invalid order" do
      post :create, params: { order_id: 999999, rating: 5 }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "GET #show" do
    let(:order) { create(:order, shop: shop, status: :delivered, customer: customer) }

    it "returns order info when not reviewed" do
      get :show, params: { id: order.id }
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["order_id"]).to eq(order.id)
    end

    it "returns already_reviewed when review exists" do
      create(:order_review, order: order, shop: shop, customer: customer)
      get :show, params: { id: order.id }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["already_reviewed"]).to be true
    end

    it "returns 404 for non-existent order" do
      get :show, params: { id: 999999 }
      expect(response).to have_http_status(:not_found)
    end
  end
end
