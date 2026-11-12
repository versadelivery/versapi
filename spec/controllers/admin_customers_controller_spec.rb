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

    it "returns the last delivery address of this shop only when asked" do
      own = create(:customer, created_by_shop: shop, cellphone: "85991520090")
      mine = create(:order, shop: shop, customer: own, withdrawal: false)
      create(:order_address, order: mine, address: "Rua A", number: "10", neighborhood: "Centro")
      other = create(:order, shop: create(:shop, approved: true), customer: own, withdrawal: false)
      create(:order_address, order: other, address: "Rua de outra loja", neighborhood: "Outro")

      get :index, params: { search: "85991520090" }
      expect(JSON.parse(response.body)["data"].first["attributes"]["last_address"]).to be_nil

      get :index, params: { search: "85991520090", with_last_address: "1" }
      address = JSON.parse(response.body)["data"].first["attributes"]["last_address"]
      expect(address).to include("address" => "Rua A", "number" => "10", "neighborhood" => "Centro")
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

  describe "POST #create without e-mail (PDV registration)" do
    it "registers with name and phone only" do
      expect {
        post :create, params: { customer: { name: "Maria", cellphone: "(85) 98877-6655" } }
      }.to change(Customer, :count).by(1)

      expect(response).to have_http_status(:created)
      created = Customer.find_by(cellphone: "85988776655")
      expect(created).to have_attributes(name: "Maria", created_by_shop_id: shop.id)
    end

    it "reuses the account when the phone is already registered" do
      existing = create(:customer, cellphone: "85988776655")

      expect {
        post :create, params: { customer: { name: "Outro Nome", cellphone: "85988776655" } }
      }.not_to change(Customer, :count)

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)["data"]["id"].to_i).to eq(existing.id)
      expect(existing.reload.name).not_to eq("Outro Nome")
    end

    it "requires a phone" do
      post :create, params: { customer: { name: "Sem telefone" } }

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "customer with optional address" do
    let(:address) { { address: "Rua das Flores", number: "42", neighborhood: "Centro", complement: "Apto 3", reference: "Perto da praça" } }

    it "creates the customer and saves the address as default for the shop" do
      post :create, params: { customer: { name: "Ana", cellphone: "85977776666", address: address } }

      expect(response).to have_http_status(:created)
      saved = CustomerAddress.find_by(shop_id: shop.id)
      expect(saved).to have_attributes(address: "Rua das Flores", number: "42", complement: "Apto 3", is_default: true)
      expect(JSON.parse(response.body)["data"]["attributes"]["default_address"]).to include("address" => "Rua das Flores")
    end

    it "hides the provisional e-mail of customers registered with phone only" do
      post :create, params: { customer: { name: "Ana", cellphone: "85977776666" } }

      expect(JSON.parse(response.body)["data"]["attributes"]["email"]).to be_nil
    end

    it "creates the customer without address" do
      expect {
        post :create, params: { customer: { name: "Ana", cellphone: "85977776666" } }
      }.not_to change(CustomerAddress, :count)
      expect(response).to have_http_status(:created)
    end

    it "links the neighborhood registered by the shop when the name matches" do
      config = create(:shop_delivery_config, shop: shop)
      neighborhood = config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 5)

      post :create, params: { customer: { name: "Ana", cellphone: "85977776666", address: address } }

      expect(CustomerAddress.find_by(shop_id: shop.id).shop_delivery_neighborhood_id).to eq(neighborhood.id)
    end

    it "edits the saved address instead of duplicating it" do
      own = create(:customer, created_by_shop: shop)
      saved = CustomerAddress.create!(customer: own, shop: shop, address: "Rua Velha", is_default: true)

      put :update, params: { id: own.id, customer: { name: own.name, address: { id: saved.id, address: "Rua Nova", number: "7" } } }

      expect(response).to have_http_status(:ok)
      expect(CustomerAddress.where(customer_id: own.id).count).to eq(1)
      expect(saved.reload.address).to eq("Rua Nova")
    end

    it "lists the default address on index and show" do
      own = create(:customer, created_by_shop: shop)
      CustomerAddress.create!(customer: own, shop: shop, address: "Rua Velha", is_default: true)

      get :index
      listed = JSON.parse(response.body)["data"].find { |c| c["id"].to_i == own.id }
      expect(listed["attributes"]["default_address"]["address"]).to eq("Rua Velha")

      get :show, params: { id: own.id }
      expect(JSON.parse(response.body)["customer"]["data"]["attributes"]["default_address"]["address"]).to eq("Rua Velha")
    end
  end

  describe "customer addresses" do
    let!(:own) { create(:customer, created_by_shop: shop) }
    let(:address) { { address: "Rua A", number: "10", neighborhood: "Centro" } }

    it "creates, lists and switches the default address" do
      post :create_address, params: { id: own.id, address: address.merge(is_default: true) }
      expect(response).to have_http_status(:created)

      post :create_address, params: { id: own.id, address: { address: "Rua B", is_default: true } }
      get :addresses, params: { id: own.id }

      rows = JSON.parse(response.body)["data"].map { |row| row["attributes"] }
      expect(rows.map { |row| row["address"] }).to eq([ "Rua B", "Rua A" ])
      expect(rows.map { |row| row["is_default"] }).to eq([ true, false ])
    end

    it "does not duplicate the same address" do
      2.times { post :create_address, params: { id: own.id, address: address } }

      expect(CustomerAddress.where(customer: own).count).to eq(1)
    end

    it "updates and deletes an address" do
      saved = CustomerAddress.create!(customer: own, shop: shop, address: "Rua A")

      patch :update_address, params: { id: own.id, address_id: saved.id, address: { is_default: true } }
      expect(saved.reload.is_default).to be true

      delete :destroy_address, params: { id: own.id, address_id: saved.id }
      expect(response).to have_http_status(:no_content)
      expect(CustomerAddress.exists?(saved.id)).to be false
    end

    it "hides addresses saved by another shop" do
      CustomerAddress.create!(customer: own, shop: create(:shop, approved: true), address: "Rua Secreta")

      get :addresses, params: { id: own.id }

      expect(JSON.parse(response.body)["data"]).to be_empty
    end

    it "does not expose a customer of another shop" do
      stranger = create(:customer, created_by_shop: create(:shop, approved: true))

      get :addresses, params: { id: stranger.id }

      expect(response).to have_http_status(:not_found)
    end

    it "prefers the saved default over the last order address in the PDV search" do
      order = create(:order, shop: shop, customer: own, withdrawal: false)
      create(:order_address, order: order, address: "Rua do Pedido", neighborhood: "Velho")
      CustomerAddress.create!(customer: own, shop: shop, address: "Rua Padrao", number: "7", is_default: true)

      get :index, params: { search: own.cellphone, with_last_address: "1" }

      attributes = JSON.parse(response.body)["data"].first["attributes"]
      expect(attributes["last_address"]).to include("address" => "Rua Padrao", "number" => "7")
      expect(attributes["addresses"].map { |row| row["address"] }).to eq([ "Rua Padrao" ])
    end
  end
end
