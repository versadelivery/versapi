require "rails_helper"

RSpec.describe "Endurecimento de segurança", type: :request do
  let(:shop) { create(:shop, approved: true) }
  let(:owner) { create(:user, shop: shop) }

  def auth(user)
    { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}" }
  end

  def json
    JSON.parse(response.body)
  end

  def attributes
    json.dig("data", "attributes")
  end

  def payment_config!(**attrs)
    config = shop.shop_payment_config || shop.build_shop_payment_config
    config.update!(cash: true, cash_pdv: true, **attrs)
    config
  end

  def employee(*permissions)
    create(:user, shop: shop, role: :employee, permissions: [ "app.access", *permissions ])
  end

  describe "/sidekiq em produção" do
    after do
      allow(Rails).to receive(:env).and_call_original
      Rails.application.reload_routes!
    end

    def reload_as_production(user: nil, password: nil)
      allow(ENV).to receive(:values_at).and_call_original
      allow(ENV).to receive(:values_at).with("SIDEKIQ_USERNAME", "SIDEKIQ_PASSWORD").and_return([ user, password ])
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("production"))
      Rails.application.reload_routes!
    end

    it "não existe sem usuário e senha nas envs" do
      reload_as_production

      get "/sidekiq"

      expect(response).to have_http_status(:not_found)
    end

    it "exige HTTP basic auth com as envs" do
      reload_as_production(user: "ops", password: "s3gredo")

      get "/sidekiq"
      expect(response).to have_http_status(:unauthorized)

      get "/sidekiq", headers: { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("ops", "errada") }
      expect(response).to have_http_status(:unauthorized)

      get "/sidekiq", headers: { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("ops", "s3gredo") }
      expect(response).to have_http_status(:ok)
    end
  end

  describe "segredos da loja" do
    before do
      payment_config!(asaas_api_key: "chave-secreta", asaas_webhook_token: "token-secreto", asaas_document: "52998224725",
                      pix_key: "chave-pix", manual_pix: true, manual_pix_payment_moment: "on_delivery")
    end

    it "não saem no endpoint público da loja" do
      get "/customers/shops/#{shop.slug}"

      config = attributes.dig("shop_payment_config", "data", "attributes")
      expect(config).to include("cash" => true)
      expect(config).to have_key("asaas_pix")
      expect(config.keys).not_to include("asaas_api_key", "asaas_webhook_token", "asaas_document")
      expect(config["pix_key"]).to be_nil
      expect(response.body).not_to include("chave-secreta", "token-secreto", "chave-pix")
    end

    it "continuam na tela de configuração do dono" do
      get "/shop_payment_configs", headers: auth(owner)

      expect(attributes).to include("asaas_api_key" => "chave-secreta", "asaas_webhook_token" => "token-secreto", "pix_key" => "chave-pix")
    end
  end

  describe "GET /orders/:id" do
    let(:customer) { create(:customer, cellphone: "85992004377") }
    let(:order) { create(:order, shop: shop, customer: customer, customer_phone: "85992004377") }

    before { shop.create_shop_billing_config!(document: "529.982.247-25", billing_email: "cobranca@example.com") unless shop.shop_billing_config }

    it "anônimo não recebe contato do cliente nem dado interno da loja" do
      get "/orders/#{order.id}", params: { order_token: order.public_token }

      expect(response).to have_http_status(:ok)
      expect(attributes.dig("customer", "data", "attributes")).to include("cellphone" => "•••••4377", "email" => nil, "id" => nil)
      expect(attributes.dig("shop", "data", "attributes").keys).not_to include("document", "billing_status", "billing_tiers", "email")
      expect(response.body).not_to include("85992004377", customer.email.to_s.presence || "85992004377")
    end

    it "anônimo vê o próprio endereço de entrega, sem coordenadas" do
      order.create_order_address!(address: "Rua do Pedido", number: "7", latitude: -3.7, longitude: -38.5)

      get "/orders/#{order.id}", params: { order_token: order.public_token }

      expect(attributes.dig("address", "data", "attributes")).to include("address" => "Rua do Pedido", "latitude" => nil, "longitude" => nil)
    end

    it "last_order_info só devolve o ponto no mapa para loja com taxa por km" do
      order.create_order_address!(address: "Rua do Pedido", number: "7", latitude: -3.7, longitude: -38.5)
      config = shop.shop_delivery_config || create(:shop_delivery_config, shop: shop)
      lookup = -> { get "/customers/orders/last_order_info", params: { phone: "85992004377", shop_id: shop.id } }

      lookup.call
      expect(json["address"]).to include("address" => "Rua do Pedido", "latitude" => nil, "longitude" => nil)

      config.update_columns(delivery_fee_kind: ShopDeliveryConfig.delivery_fee_kinds[:per_km])
      lookup.call
      expect(json.dig("address", "latitude")).to be_present
    end

    it "sem o código (ou com código errado) só mostra o andamento" do
      order.create_order_address!(address: "Rua do Pedido", number: "7")

      [ {}, { order_token: "errado" }, { order_token: create(:order, shop: shop).public_token } ].each do |query|
        get "/orders/#{order.id}", params: query

        expect(response).to have_http_status(:ok)
        expect(attributes.keys).to contain_exactly("id", "status", "paid_at", "restricted")
        expect(response.body).not_to include("Rua do Pedido", "4377")
      end
    end

    it "o cliente logado dono do pedido vê tudo sem código, outro cliente não" do
      bearer = ->(who) { { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(customer: who).token}" } }

      get "/orders/#{order.id}", headers: bearer.call(customer)
      expect(attributes.dig("customer", "data", "attributes", "cellphone")).to eq("85992004377")
      expect(attributes.dig("shop", "data", "attributes").keys).not_to include("document")

      get "/orders/#{order.id}", headers: bearer.call(create(:customer))
      expect(attributes["restricted"]).to be(true)
    end

    it "token vencido ou inválido pede login" do
      get "/orders/#{order.id}", headers: { "Authorization" => "Bearer invalido" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "todo pedido nasce com código e a lista por telefone o leva" do
      expect(order.public_token).to match(/\A\h{32}\z/)

      get "/customers/orders/by_phone", params: { phone: "85992004377" }

      expect(json.dig("data", 0, "attributes", "public_token")).to eq(order.public_token)
    end

    it "a avaliação por id não revela o nome do cliente" do
      order.update_columns(customer_name: "Nome Sigiloso")
      create(:order_review, order: order, shop: shop, customer: customer)

      get "/reviews/#{order.id}"

      expect(json["already_reviewed"]).to be(true)
      expect(response.body).not_to include("Nome Sigiloso")
    end

    it "a equipe da loja continua recebendo tudo" do
      get "/orders/#{order.id}", headers: auth(owner)

      expect(attributes.dig("customer", "data", "attributes")).to include("cellphone" => "85992004377")
      expect(attributes.dig("shop", "data", "attributes")).to include("document", "billing_status")
    end

    it "by_phone devolve o mesmo formato mascarado e recusa telefone curto" do
      order

      get "/customers/orders/by_phone", params: { phone: "85992004377" }
      expect(json["data"].size).to eq(1)
      expect(response.body).not_to include("85992004377")

      get "/customers/orders/by_phone", params: { phone: "abc" }
      expect(response).to have_http_status(:bad_request)
    end

    it "last_order_info sem loja não devolve endereço" do
      order.create_order_address!(address: "Rua Secreta", number: "1")

      get "/customers/orders/last_order_info", params: { phone: "85992004377" }

      expect(json).to eq({})
    end
  end

  it "desconto de retirada em % arredonda meio centavo para cima, como as telas" do
    config = shop.shop_delivery_config || create(:shop_delivery_config, shop: shop)
    config.update!(pickup_adjustment_type: :discount, pickup_adjustment_value: 7.5, pickup_value_type: :percentage)
    order = create(:order, shop: shop, withdrawal: true, total_items_price: 8.2)

    Orders::Interactors::ApplyPickupAdjustment.call(order: order, shop: shop.reload)

    expect(order.reload.pickup_adjustment_amount).to eq(-0.62)
  end

  describe "pedido" do
    let(:group) { create(:catalog_group, shop: shop) }
    let(:meat) do
      create(:catalog_item, catalog_group: group, item_type: :weight_per_kg, price: 89.9, price_with_discount: nil,
                            min_weight: 0.5, max_weight: 5)
    end

    before do
      payment_config!
      allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
    end

    def place(weight: 0.5, headers: {})
      post "/orders", headers: headers, as: :json, params: { order: {
        shop_id: shop.id, withdrawal: true, payment_method: "cash", customer_name: "Teste",
        customer_phone: "85999990000", items: [ { catalog_item_id: meat.id, quantity: 1, weight: weight } ]
      } }
    end

    it "recusa peso fora dos limites do item para o cliente" do
      expect { place(weight: 0.001) }.not_to change(Order, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["error"]).to include("Peso mínimo")

      expect { place(weight: 50) }.not_to change(Order, :count)
    end

    it "aceita no mínimo do item" do
      place(weight: 0.5)

      expect(response).to have_http_status(:created), response.body
      expect(json["order_token"]).to eq(Order.find(json["order_id"]).public_token)
    end

    it "a equipe lança o peso lido na balança" do
      place(weight: 0.3, headers: auth(owner))

      expect(response).to have_http_status(:created), response.body
    end

    it "usuário sem pdv.manage não cria pedido" do
      expect { place(headers: auth(employee("orders.view"))) }.not_to change(Order, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "edição ignora total e preço enviados pelo cliente" do
      place(weight: 1, headers: auth(owner))
      order = Order.find(json["order_id"])
      item = order.order_items.first
      total = order.total_price

      patch "/orders/#{order.id}/edit", headers: auth(owner), as: :json, params: { order: {
        total: -50, items: [ { id: item.id, price: 0.01, quantity: 2 } ]
      } }

      expect(response).to have_http_status(:ok)
      expect(item.reload.price).to eq(89.9)
      expect(order.reload.total_price).to eq(total * 2)

      patch "/orders/#{order.id}/edit", headers: auth(owner), as: :json, params: { order: { total: 1 } }
      expect(order.reload.total_price).to eq(total * 2)
    end

    it "o serviço ignora total e preço mesmo sem strong params (canal do painel)" do
      place(weight: 1, headers: auth(owner))
      order = Order.find(json["order_id"])
      total = order.total_price

      Orders::Organizers::Edit.call(order_id: order.id, shop_id: shop.id,
                                    params: { total: -50, payment_method: "cash", items: [ { id: order.order_items.first.id, price: 0.01 } ] })
      Orders::Organizers::Update.call(order_id: order.id, shop_id: shop.id, params: { total: -50 })

      expect(order.reload.total_price).to eq(total)
    end
  end
end
