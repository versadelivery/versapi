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
          double(success?: false, error: "Loja fechada", error_details: nil)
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
    end
  end

  describe "POST #create with weight_confirmed" do
    let(:catalog_group) { create(:catalog_group, shop: shop) }
    let(:kg_item) do
      create(:catalog_item, catalog_group: catalog_group, price: 10.0, price_with_discount: nil, item_type: :weight_per_kg,
                            measure_interval: 0.001, min_weight: 0.001, max_weight: 999)
    end
    let(:params) do
      { order: { shop_id: shop.id, withdrawal: true, payment_method: "cash", customer_name: "Balcao", customer_phone: "11999990000",
                 items: [ { catalog_item_id: kg_item.id, quantity: 1, weight: 0.842, weight_confirmed: true } ] } }
    end

    before { allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false) }

    it "keeps the flag when the staff launches the order (a counter sale read from a label)" do
      request.headers["Authorization"] = "Bearer #{auth_token}"

      post :create, params: params, as: :json

      expect(response).to have_http_status(:created)
      expect(Order.last.order_items.first).to have_attributes(weight: 0.842, weight_confirmed: true)
    end

    it "ignores the flag when an anonymous customer sends it" do
      post :create, params: params, as: :json

      expect(response).to have_http_status(:created)
      expect(Order.last.order_items.first.weight_confirmed).to be false
    end
  end

  describe "POST #create creating a customer from the phone" do
    before { allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false) }

    it "does not give the new customer a guessable password" do
      request.headers["Authorization"] = "Bearer #{auth_token}"
      item = create(:catalog_item, catalog_group: create(:catalog_group, shop: shop), price: 10.0, price_with_discount: nil)

      post :create, params: { order: { shop_id: shop.id, withdrawal: true, payment_method: "cash", customer_name: "Maria",
                                       customer_phone: "11988887777", items: [ { catalog_item_id: item.id, quantity: 1 } ] } }, as: :json

      customer = Customer.find_by(cellphone: "11988887777")
      expect(customer).to be_present
      expect(customer.authenticate("temp123456")).to be false
    end
  end

  describe "POST #create with another shop_id" do
    let(:other_shop) { create(:shop, approved: true) }
    let(:other_item) do
      create(:catalog_item, catalog_group: create(:catalog_group, shop: other_shop), price: 10.0, price_with_discount: nil)
    end

    before { allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false) }

    it "keeps the staff order in the staff shop even if the body names another shop" do
      request.headers["Authorization"] = "Bearer #{auth_token}"
      own_item = create(:catalog_item, catalog_group: create(:catalog_group, shop: shop), price: 10.0, price_with_discount: nil)

      post :create, params: { order: { shop_id: other_shop.id, withdrawal: true, payment_method: "cash", customer_name: "Balcao",
                                       customer_phone: "11999990000", items: [ { catalog_item_id: own_item.id, quantity: 1 } ] } }, as: :json

      expect(response).to have_http_status(:created)
      expect(Order.last.shop_id).to eq(shop.id)
    end

    it "does not accept another shop's item from the staff" do
      request.headers["Authorization"] = "Bearer #{auth_token}"

      post :create, params: { order: { shop_id: other_shop.id, withdrawal: true, payment_method: "cash", customer_name: "Balcao",
                                       customer_phone: "11999990000", items: [ { catalog_item_id: other_item.id, quantity: 1 } ] } }, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(Order.where(shop_id: other_shop.id)).to be_empty
    end
  end

  describe "PATCH #edit" do
    before { request.headers["Authorization"] = "Bearer #{auth_token}" }
    let(:catalog_group) { create(:catalog_group, shop: shop) }
    let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0) }
    let(:order) { create(:order, shop: shop, status: :received, total_items_price: 40.0, total_price: 40.0) }
    let!(:item1) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, quantity: 1, total_price: 20.0) }
    let!(:item2) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, quantity: 1, total_price: 20.0) }

    it "edits items, removes items and updates order fields" do
      patch :edit, params: { id: order.id, order: {
        items: [ { id: item1.id, quantity: 2 } ],
        removed_item_ids: [ item2.id ],
        withdrawal: true
      } }

      expect(response).to have_http_status(:ok)
      expect(item1.reload.quantity).to eq(2)
      expect(order.order_items.reload.map(&:id)).to eq([ item1.id ])
      expect(order.reload.withdrawal).to be true
      expect(order.manual_adjustment).to eq(0)
    end

    it "ignores manual adjustment values sent in order edits" do
      patch :edit, params: { id: order.id, order: { manual_adjustment: 25 } }

      expect(response).to have_http_status(:ok)
      expect(order.reload.manual_adjustment).to eq(0)
      expect(order.total_price).to eq(40.0)
    end

    it "clears an item's extras when the JSON body sends an empty extras_ids" do
      extra = CatalogItemExtra.create!(catalog_item: catalog_item, name: "Queijo", price: 2.0)
      item1.order_item_extras.create!(catalog_item_extra: extra, name: extra.name, price: extra.price)

      patch :edit, params: { id: order.id, order: { items: [ { id: item1.id, extras_ids: [] } ] } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(item1.order_item_extras.reload.count).to eq(0)
    end

    it "confirms the weight of a line and adds a confirmed weighed line in one edit" do
      kg_item = create(:catalog_item, catalog_group: catalog_group, price: 10.0, price_with_discount: nil, item_type: :weight_per_kg)
      weighed = create(:order_item, order: order, catalog_item: kg_item, item_type: :weight_per_kg,
                                    price: 10.0, quantity: 1, weight: 1.0, total_price: 10.0)

      patch :edit, params: { id: order.id, order: {
        items: [ { id: weighed.id, weight: 8.055, weight_confirmed: true } ],
        new_items: [ { catalog_item_id: kg_item.id, quantity: 1, weight: 2.5, weight_confirmed: true } ]
      } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(weighed.reload).to have_attributes(weight: 8.055, weight_confirmed: true)
      expect(weighed.total_price).to eq(80.55)
      added = order.order_items.reload.where.not(id: [ item1.id, item2.id, weighed.id ]).first
      expect(added).to have_attributes(weight: 2.5, weight_confirmed: true, total_price: 25.0)
      item = JSON.parse(response.body).dig("order", "data", "attributes", "items")
      expect(item).to be_present
    end

    it "edits the weight of a weight-based item and recalculates its total and the order total" do
      kg_item = create(:catalog_item, catalog_group: catalog_group, price: 12.0, item_type: :weight_per_kg)
      weighed = create(:order_item, order: order, catalog_item: kg_item, item_type: :weight_per_kg,
                                    price: 12.0, quantity: 1, weight: 1.0, total_price: 12.0)

      patch :edit, params: { id: order.id, order: { items: [ { id: weighed.id, weight: 2.2 } ] } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(weighed.reload.weight).to eq(2.2)
      expect(weighed.total_price).to eq(26.4)
      expect(order.reload.total_items_price).to eq(66.4)
    end

    it "edits extras, prepare methods and steps of an item in one request and recalculates totals" do
      extra = CatalogItemExtra.create!(catalog_item: catalog_item, name: "Queijo", price: 3.0)
      method = CatalogItemPrepareMethod.create!(catalog_item: catalog_item, name: "Bife")
      step = CatalogItemStep.create!(catalog_item: catalog_item, name: "Ponto", required: true)
      option = CatalogItemStepOption.create!(catalog_item_step: step, name: "Bem passado", price: 2.0)

      patch :edit, params: { id: order.id, order: { items: [ {
        id: item1.id, extras_ids: [ extra.id ], prepare_methods_ids: [ method.id ],
        steps: [ { catalog_item_step_id: step.id, catalog_item_step_option_id: option.id } ]
      } ] } }, as: :json

      expect(response).to have_http_status(:ok), response.body
      expect(item1.order_item_extras.reload.map(&:name)).to eq([ "Queijo" ])
      expect(item1.order_item_prepare_methods.reload.map(&:name)).to eq([ "Bife" ])
      expect(item1.order_item_steps.reload.map(&:value)).to eq([ "Bem passado" ])
      expect(item1.reload.total_price).to eq(25.0)
      expect(order.reload.total_items_price).to eq(45.0)
    end

    it "returns the reason when a required step is missing" do
      step = CatalogItemStep.create!(catalog_item: catalog_item, name: "Ponto", required: true)
      CatalogItemStepOption.create!(catalog_item_step: step, name: "Mal passado", price: 0)

      patch :edit, params: { id: order.id, order: { items: [ { id: item1.id, steps: [] } ] } }, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to include("etapa obrigatória 'Ponto'")
    end

    it "adds new items to the order" do
      other_item = create(:catalog_item, catalog_group: catalog_group, price: 10.0)

      expect {
        patch :edit, params: { order: { new_items: [ { catalog_item_id: other_item.id, quantity: 2, price: 10.0, extras_ids: [], steps: [] } ] }, id: order.id }
      }.to change { order.order_items.count }.by(1)

      expect(response).to have_http_status(:ok)
    end

    it "returns the updated order" do
      patch :edit, params: { id: order.id, order: { payment_method: "debit" } }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["order"]["data"]["id"]).to eq(order.id.to_s)
    end

    it "returns 422 with the error when the edit is invalid" do
      patch :edit, params: { id: order.id, order: { removed_item_ids: [ item1.id, item2.id ] } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to include("pelo menos 1 item")
      expect(order.order_items.count).to eq(2)
    end

    it "returns 404 for an order from another shop and does not change it" do
      other_order = create(:order, shop: create(:shop, approved: true), status: :received)
      patch :edit, params: { id: other_order.id, order: { payment_method: "debit" } }
      expect(response).to have_http_status(:not_found)
      expect(other_order.reload.payment_method).not_to eq("debit")
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      patch :edit, params: { id: order.id, order: { payment_method: "debit" } }
      expect(response).to have_http_status(:unauthorized)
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

    it "marks the order as paid and unpaid from a boolean paid_at (what the clients send)" do
      put :update, params: { id: order.id, order: { paid_at: true } }, as: :json
      expect(response).to have_http_status(:ok)
      expect(order.reload.paid_at).to be_present

      put :update, params: { id: order.id, order: { paid_at: false } }, as: :json
      expect(response).to have_http_status(:ok)
      expect(order.reload.paid_at).to be_nil
    end

    it "updates the observation" do
      put :update, params: { id: order.id, order: { observation: "sem cebola" } }, as: :json
      expect(response).to have_http_status(:ok)
      expect(order.reload.observation).to eq("sem cebola")
    end

    it "returns the validation message for an invalid change (pickup cannot leave for delivery)" do
      order.update_columns(status: Order.statuses[:ready], withdrawal: true)
      put :update, params: { id: order.id, order: { status: "left_for_delivery" } }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to be_a(String)
    end
  end

  describe "POST #create remembering the delivery address (PDV)" do
    let(:catalog_item) { create(:catalog_item, catalog_group: create(:catalog_group, shop: shop), price: 30.0, price_with_discount: nil) }
    let(:params) do
      { order: { shop_id: shop.id, withdrawal: false, payment_method: "cash", customer_name: "Joana", customer_phone: "11977776666",
                 address: { address: "Rua das Flores, 100", neighborhood: "Centro" },
                 items: [ { catalog_item_id: catalog_item.id, quantity: 1 } ] } }
    end

    before do
      allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
      create(:shop_delivery_config, :fixed, shop: shop)
      request.headers["Authorization"] = "Bearer #{auth_token}"
    end

    it "adds the address to the customer's book" do
      post :create, params: params, as: :json

      expect(response).to have_http_status(:created)
      saved = CustomerAddress.find_by(shop: shop, customer: Customer.find_by(cellphone: "11977776666"))
      expect(saved).to have_attributes(address: "Rua das Flores, 100", neighborhood: "Centro", is_default: false)
    end

    it "makes it the default when the attendant asks" do
      params[:order][:set_default_address] = true
      post :create, params: params, as: :json

      expect(CustomerAddress.find_by(shop: shop).is_default).to be true
    end

    it "does not save addresses for pickup orders" do
      params[:order][:withdrawal] = true
      post :create, params: params, as: :json

      expect(CustomerAddress.count).to eq(0)
    end
  end

  describe "POST #create with shared complements" do
    it "keeps the complements chosen in the PDV" do
      allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
      request.headers["Authorization"] = "Bearer #{auth_token}"
      item = create(:catalog_item, catalog_group: create(:catalog_group, shop: shop), price: 20.0, price_with_discount: nil)
      group = CatalogComplementGroup.create!(shop: shop, name: "Bordas")
      option = CatalogComplementOption.create!(catalog_complement_group: group, name: "Catupiry", price: 5.0)

      post :create, params: { order: { shop_id: shop.id, withdrawal: true, payment_method: "cash", customer_name: "Balcão",
                                       items: [ { catalog_item_id: item.id, quantity: 1, selected_shared_complements_ids: [ option.id ] } ] } }, as: :json

      expect(response).to have_http_status(:created)
      expect(Order.last.order_items.first.order_item_complements.map(&:catalog_complement_option_id)).to eq([ option.id ])
    end
  end

  describe "POST #create from the site (guest, no staff login)" do
    let(:catalog_item) { create(:catalog_item, catalog_group: create(:catalog_group, shop: shop), price: 30.0, price_with_discount: nil) }
    let(:params) do
      { order: { shop_id: shop.id, withdrawal: false, payment_method: "cash", customer_name: "Almeida Guerra", customer_phone: "85992004377",
                 address: { address: "Major Barreto", number: "1300", neighborhood: "Centro" },
                 items: [ { catalog_item_id: catalog_item.id, quantity: 1 } ] } }
    end

    before do
      allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
      create(:shop_delivery_config, :fixed, shop: shop)
    end

    it "saves the address in the same book the PDV reads, and the PDV finds the customer with it" do
      post :create, params: params, as: :json
      expect(response).to have_http_status(:created)

      saved = CustomerAddress.find_by(shop: shop)
      expect(saved).to have_attributes(address: "Major Barreto", number: "1300", neighborhood: "Centro")
      expect(saved.customer).to have_attributes(name: "Almeida Guerra", cellphone: "85992004377")
    end

    it "uses the registration the customer made on the site (masked phone) instead of creating another" do
      registered = create(:customer, name: "Almeida", cellphone: "85 99200-4377", email: "almeida@example.com")

      expect { post :create, params: params, as: :json }.not_to change(Customer, :count)

      expect(Order.last.customer).to eq(registered)
      expect(CustomerAddress.find_by(shop: shop).customer).to eq(registered)
    end

    it "does not let a guest set the default address" do
      params[:order][:set_default_address] = true
      post :create, params: params, as: :json

      expect(CustomerAddress.find_by(shop: shop).is_default).to be false
    end
  end
end
