require "rails_helper"

RSpec.describe Customers::OrdersController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer, group: shop.group) }

  def auth_token
    Auth::Jwt::EncodeToken.call(customer: customer).token
  end

  before { request.headers["Authorization"] = "Bearer #{auth_token}" }

  describe "GET #index" do
    it "returns orders belonging to the current customer" do
      order = create(:order, shop: shop, customer: customer)
      other_customer = create(:customer)
      create(:order, shop: shop, customer: other_customer)

      get :index

      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      ids = data.map { |d| d["id"].to_i }
      expect(ids).to include(order.id)
      expect(ids.length).to eq(1)
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      get :index
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "GET #last_order_info" do
    it "returns 400 when phone is missing" do
      get :last_order_info
      expect(response).to have_http_status(:bad_request)
    end

    it "returns the saved address book entry of the shop (default first), with the number in its own field" do
      customer = create(:customer, group: shop.group, cellphone: "85992004377")
      CustomerAddress.create!(customer: customer, shop: shop, address: "Rua Antiga", number: "1")
      CustomerAddress.create!(customer: customer, shop: shop, address: "Rua Padrao", number: "S/N", neighborhood: "Centro", is_default: true)

      get :last_order_info, params: { phone: "(85) 99200-4377", shop_id: shop.id }

      expect(JSON.parse(response.body)["address"]).to include("address" => "Rua Padrao", "number" => "S/N", "neighborhood" => "Centro")
    end

    it "does not use the book of another shop" do
      other_shop = create(:shop, approved: true)
      customer = create(:customer, group: other_shop.group, cellphone: "85992004377")
      CustomerAddress.create!(customer: customer, shop: other_shop, address: "Rua de Outra Loja")

      get :last_order_info, params: { phone: "85992004377", shop_id: shop.id }

      expect(JSON.parse(response.body)).to eq({})
    end

    it "returns empty hash when no order found" do
      get :last_order_info, params: { phone: "11999999999" }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq({})
    end
  end

  describe "GET #by_phone" do
    it "returns 400 when phone is missing" do
      get :by_phone
      expect(response).to have_http_status(:bad_request)
    end

    it "returns orders matching the phone" do
      order = create(:order, shop: shop, customer_phone: "11999999999")
      get :by_phone, params: { phone: "11999999999" }
      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      ids = data.map { |d| d["id"].to_i }
      expect(ids).to include(order.id)
    end
  end

  describe "POST #create" do
    it "returns 422 when organizer fails" do
      allow(Orders::Organizers::Create).to receive(:call).and_return(
        double(success?: false, error: "Loja indisponível", error_details: nil)
      )
      post :create, params: { order: { shop_id: shop.id, payment_method: "cash" } }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "returns 201 when organizer succeeds" do
      order = create(:order, shop: shop, customer: customer)
      allow(Orders::Organizers::Create).to receive(:call).and_return(
        double(success?: true, order: order)
      )
      post :create, params: { order: { shop_id: shop.id, payment_method: "cash" } }
      expect(response).to have_http_status(:created)
    end
  end
end
