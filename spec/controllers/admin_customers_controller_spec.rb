require "rails_helper"

RSpec.describe AdminCustomersController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:customer) { create(:customer) }

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
  end

  describe "GET #index" do
    it "returns customers who have ordered from this shop" do
      order = create(:order, shop: shop, customer: customer)

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      ids = data.map { |d| d["id"].to_i }
      expect(ids).to include(customer.id)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :index
      expect(response).to have_http_status(:unauthorized)
    end

    it "supports search by name" do
      order = create(:order, shop: shop, customer: customer)
      other_customer = create(:customer, name: "Zeta Test")
      create(:order, shop: shop, customer: other_customer)

      get :index, params: { search: customer.name[0..3] }

      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET #show" do
    it "returns customer details" do
      get :show, params: { id: customer.id }
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["customer"]).to be_present
      expect(body["orders"]).to be_present
    end
  end

  describe "POST #create" do
    it "creates a customer" do
      expect {
        post :create, params: {
          customer: {
            name: "New Customer",
            email: "newcustomer@example.com",
            cellphone: "11987654321"
          }
        }
      }.to change(Customer, :count).by(1)
      expect(response).to have_http_status(:created)
    end

    it "returns 422 on failure" do
      post :create, params: { customer: { name: "", email: "invalid" } }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "PATCH #toggle_block" do
    it "blocks the customer" do
      patch :toggle_block, params: { id: customer.id, blocked: true }
      expect(response).to have_http_status(:ok)
      expect(customer.reload.blocked).to be true
    end

    it "unblocks the customer" do
      customer.update!(blocked: true)
      patch :toggle_block, params: { id: customer.id, blocked: false }
      expect(customer.reload.blocked).to be false
    end
  end
end
