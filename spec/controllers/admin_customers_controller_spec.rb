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

    it "finds a customer by a masked phone number" do
      own = create(:customer, created_by_shop: shop, cellphone: "85991520090")
      create(:customer, created_by_shop: shop, cellphone: "11987654321")

      get :index, params: { search: "(85) 99152" }

      ids = JSON.parse(response.body)["data"].map { |d| d["id"].to_i }
      expect(ids).to eq([ own.id ])
    end

    it "treats % in the search as a literal" do
      create(:customer, created_by_shop: shop, name: "Ana")

      get :index, params: { search: "%" }

      expect(JSON.parse(response.body)["data"]).to be_empty
    end

    it "lists only customers of this shop" do
      stranger = create(:customer, created_by_shop: create(:shop, approved: true))
      mine = create(:customer, created_by_shop: shop)

      get :index

      ids = JSON.parse(response.body)["data"].map { |d| d["id"].to_i }
      expect(ids).to include(mine.id)
      expect(ids).not_to include(stranger.id)
    end
  end

  describe "GET #show" do
    it "returns customer details" do
      create(:order, shop: shop, customer: customer)
      get :show, params: { id: customer.id }
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["customer"]).to be_present
      expect(body["orders"]).to be_present
    end

    it "does not expose customers of other shops" do
      other_shop = create(:shop, approved: true)
      stranger = create(:customer, created_by_shop: other_shop)
      create(:order, shop: other_shop, customer: stranger)

      get :show, params: { id: stranger.id }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PUT #update" do
    it "updates a customer created by this shop" do
      own = create(:customer, created_by_shop: shop)

      put :update, params: { id: own.id, customer: { name: "Novo Nome" } }

      expect(response).to have_http_status(:ok)
      expect(own.reload.name).to eq("Novo Nome")
      expect(JSON.parse(response.body)["data"]["attributes"]["editable"]).to be true
    end

    it "refuses to edit a customer that only ordered here (own login data)" do
      create(:order, shop: shop, customer: customer)

      put :update, params: { id: customer.id, customer: { email: "hijack@example.com" } }

      expect(response).to have_http_status(:forbidden)
      expect(customer.reload.email).not_to eq("hijack@example.com")
    end

    it "does not touch customers of other shops" do
      stranger = create(:customer, created_by_shop: create(:shop, approved: true))

      put :update, params: { id: stranger.id, customer: { email: "hijack@example.com" } }

      expect(response).to have_http_status(:not_found)
      expect(stranger.reload.email).not_to eq("hijack@example.com")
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
    before { create(:order, shop: shop, customer: customer) }

    it "does not block customers of other shops" do
      stranger = create(:customer, created_by_shop: create(:shop, approved: true))

      patch :toggle_block, params: { id: stranger.id, blocked: true }

      expect(response).to have_http_status(:not_found)
      expect(stranger.reload.blocked).to be false
    end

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
