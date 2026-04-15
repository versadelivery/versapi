require "rails_helper"

RSpec.describe Customers::OrderReviewsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer) }

  describe "GET #index" do
    it "returns positive recent reviews for the shop without authentication" do
      order = create(:order, shop: shop, customer: customer, status: :delivered)
      create(:order_review, order: order, shop: shop, customer: customer, rating: 5)

      get :index, params: { shop_id: shop.slug }

      expect(response).to have_http_status(:ok)
    end

    it "does not require authentication" do
      get :index, params: { shop_id: shop.slug }
      expect(response).not_to have_http_status(:unauthorized)
    end

    it "only returns positive reviews (rating >= 4)" do
      positive_order = create(:order, shop: shop, customer: customer, status: :delivered)
      create(:order_review, order: positive_order, shop: shop, customer: customer, rating: 5)

      negative_customer = create(:customer)
      negative_order = create(:order, shop: shop, customer: negative_customer, status: :delivered)
      create(:order_review, order: negative_order, shop: shop, customer: negative_customer, rating: 2)

      get :index, params: { shop_id: shop.slug }

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      ids = body["data"].map { |d| d["id"].to_i }
      expect(ids.length).to eq(1)
    end
  end
end
