require "rails_helper"

RSpec.describe "External delivery man (Entregador sem app)", type: :request do
  let(:shop) { create(:shop, approved: true) }
  let(:owner) { create(:user, shop: shop, role: :owner) }
  let(:token) { Auth::Jwt::EncodeToken.call(user: owner).token }
  let(:headers) { { "Authorization" => "Bearer #{token}" } }

  describe "POST /users" do
    it "creates multiple external_delivery_man users without email or password, with optional phone" do
      post "/users", headers: headers, params: {
        user: {
          name: "Carlos Avulso",
          role: "external_delivery_man",
          phone: "(85) 99999-1111"
        }
      }
      expect(response).to have_http_status(:created)
      body1 = JSON.parse(response.body)
      expect(body1.dig("data", "attributes")).to include(
        "name" => "Carlos Avulso",
        "role" => "external_delivery_man",
        "email" => nil,
        "phone" => "(85) 99999-1111"
      )

      post "/users", headers: headers, params: {
        user: {
          name: "Marcos Sem Telefone",
          role: "external_delivery_man"
        }
      }
      expect(response).to have_http_status(:created)
      body2 = JSON.parse(response.body)
      expect(body2.dig("data", "attributes")).to include(
        "name" => "Marcos Sem Telefone",
        "role" => "external_delivery_man",
        "email" => nil,
        "phone" => nil
      )

      u1 = User.find(body1.dig("data", "id"))
      expect(u1.password_digest).to be_nil
      expect(u1.app_access?).to be(false)
      expect(u1.deliverer?).to be(true)
    end

    it "still requires email and password for regular delivery_man" do
      post "/users", headers: headers, params: {
        user: { name: "Motoboy Com App", role: "delivery_man" }
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "PATCH /users/:id" do
    let!(:external) do
      User.create!(shop: shop, name: "Pedro Avulso", role: :external_delivery_man, phone: "(85) 98888-0000")
    end

    it "updates name and phone without email or password" do
      patch "/users/#{external.id}", headers: headers, params: {
        user: { name: "Pedro Atualizado", phone: "(85) 97777-2222", role: "external_delivery_man" }
      }
      expect(response).to have_http_status(:ok)
      expect(external.reload.name).to eq("Pedro Atualizado")
      expect(external.phone).to eq("(85) 97777-2222")
      expect(external.email).to be_nil
    end

    it "requires email and password when promoting external_delivery_man to delivery_man" do
      patch "/users/#{external.id}", headers: headers, params: {
        user: { role: "delivery_man" }
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "clears credentials when changing a regular delivery_man to external_delivery_man" do
      regular = create(:user, shop: shop, role: :delivery_man, email: "moto@teste.com", password: "password123")
      patch "/users/#{regular.id}", headers: headers, params: {
        user: { role: "external_delivery_man", phone: "(85) 91111-2222" }
      }
      expect(response).to have_http_status(:ok)
      regular.reload
      expect(regular).to be_external_delivery_man
      expect(regular.email).to be_nil
      expect(regular.password_digest).to be_nil
      expect(regular.phone).to eq("(85) 91111-2222")
    end
  end

  describe "authentication lock-out" do
    let!(:external) do
      User.create!(shop: shop, name: "Sem Acesso", role: :external_delivery_man)
    end

    it "cannot authenticate via JWT token" do
      forged_token = Auth::Jwt::EncodeToken.call(user: external).token
      expect(User.authenticate_with_token(forged_token)).to be_nil
    end
  end

  describe "order assignment and delivery reports" do
    let!(:external) do
      User.create!(shop: shop, name: "João Avulso", role: :external_delivery_man, phone: "(85) 99123-4567")
    end
    let!(:order) do
      create(:order, shop: shop, withdrawal: false, delivery_fee: 8.0, total_price: 58.0, status: :ready, paid_at: Time.current)
    end

    it "links delivery_person_user_id and includes deliveries in sales and delivery-fee reports" do
      result = Orders::Interactors::Update.call(
        order: order,
        params: { delivery_person: "João Avulso" }
      )
      expect(result).to be_success
      order.reload
      expect(order.delivery_person).to eq("João Avulso")
      expect(order.delivery_person_user_id).to eq(external.id)

      today = Date.current.iso8601
      sales = Reports::Interactors::CalculateSalesByDeliveryPerson.call(shop: shop, start_date: today, end_date: today)
      expect(sales).to be_success
      expect(sales.data).to include(
        a_hash_including(delivery_person_id: external.id, delivery_person_name: "João Avulso", order_count: 1)
      )

      fees = Reports::Interactors::CalculateDeliveryFees.call(shop: shop, start_date: today, end_date: today)
      expect(fees).to be_success
      expect(fees.data).to include(
        a_hash_including(delivery_person: "João Avulso", order_count: 1, total_fees: 8.0)
      )
    end
  end
end
