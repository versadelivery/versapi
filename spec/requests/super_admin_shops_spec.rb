require "rails_helper"

RSpec.describe "Super admin: editar, bloquear e indicar lojas", type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:shop) { create(:shop, approved: true, approved_at: 1.day.ago) }
  let!(:owner) { create(:user, shop: shop, email: "dono@example.com", password: "123456", phone: "85900001111") }

  def bearer(**payload)
    { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(**payload).token}" }
  end

  def admin
    bearer(super_admin: super_admin)
  end

  def json
    JSON.parse(response.body)
  end

  def attributes
    json.dig("data", "attributes")
  end

  def block!(reason = "MOTIVO-SECRETO")
    patch "/super_admins/shops/#{shop.id}/block", headers: admin, params: { reason: reason }, as: :json
  end

  def login(email, password = "123456")
    post "/login", params: { email: email, password: password }, as: :json
  end

  it "edita loja e dono e responde com a lista atualizada; o login passa ao e-mail novo" do
    patch "/super_admins/shops/#{shop.id}", headers: admin, as: :json,
          params: { shop: { name: "Nome Novo" }, owner: { email: "novo@example.com" } }

    expect(response).to have_http_status(:ok)
    expect(attributes).to include("name" => "Nome Novo", "slug" => shop.slug, "blocked_at" => nil)
    expect(attributes).to include("address", "address_street", "address_state")
    expect(attributes["owner"]).to eq("name" => owner.name, "email" => "novo@example.com", "phone" => "85900001111")

    login("novo@example.com")
    expect(response).to have_http_status(:ok)
    login("dono@example.com")
    expect(response).to have_http_status(:unprocessable_entity)

    get "/customers/shops/#{shop.slug}"
    expect(response.body).to include("Nome Novo")
  end

  it "responde 422 com a mensagem do erro" do
    patch "/super_admins/shops/#{shop.id}", headers: admin, params: { owner: { email: "x" } }, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(json).to eq("error" => "E-mail inválido.")
  end

  it "diz que o e-mail é inválido quando vem vazio ou malformado, e não que já existe" do
    # outra conta sem e-mail, como a do motoboy de fora
    create(:user, shop: shop, role: :external_delivery_man, email: nil, password: nil)

    [ "", "   ", "x", "a@" ].each do |email|
      patch "/super_admins/shops/#{shop.id}", headers: admin, params: { owner: { email: email } }, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json).to eq("error" => "E-mail inválido.")
    end
    expect(owner.reload.email).to eq("dono@example.com")
  end

  it "diz que o e-mail já está em outra conta, também em maiúsculas" do
    create(:user, shop: create(:shop), email: "outro@example.com")

    [ "outro@example.com", "OUTRO@Example.com" ].each do |email|
      patch "/super_admins/shops/#{shop.id}", headers: admin, params: { owner: { email: email } }, as: :json

      expect(json).to eq("error" => "Este e-mail já está cadastrado em outra conta.")
    end
  end

  it "ignora campos fora da lista" do
    other = create(:shop, approved: true)
    before = shop.slug

    patch "/super_admins/shops/#{shop.id}", headers: admin, as: :json, params: {
      approved: false,
      shop: { approved: false, slug: "outro-link", referred_by_shop_id: other.id, blocked_at: Time.current },
      owner: { role: "employee", password: "trocada1", shop_id: other.id }
    }

    expect(response).to have_http_status(:ok)
    expect(shop.reload).to have_attributes(approved: true, slug: before, referred_by_shop_id: nil, blocked_at: nil)
    expect(owner.reload).to have_attributes(role: "owner", shop_id: shop.id)
    expect(owner.authenticate("123456")).to be_truthy
  end

  it "só o super admin usa as rotas novas" do
    customer = create(:customer)
    headers = [
      {},
      bearer(user: owner),
      bearer(customer: customer),
      bearer(user: owner, impersonated_by_super_admin_id: super_admin.id)
    ]
    before = shop.reload.attributes

    headers.each do |header|
      [ "", "/block", "/unblock", "/referrer" ].each do |path|
        patch "/super_admins/shops/#{shop.id}#{path}", headers: header, as: :json,
              params: { shop: { name: "Invadida" }, reason: "x", referrer_shop_id: create(:shop, approved: true).id }

        expect(response).to have_http_status(:unauthorized)
      end
    end
    expect(shop.reload.attributes).to eq(before)
  end

  it "responde 404 para loja inexistente" do
    [ "", "/block", "/unblock", "/referrer" ].each do |path|
      patch "/super_admins/shops/0#{path}", headers: admin, as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  it "bloqueia, trava aprovar e desativar sem e-mail e desbloqueia" do
    block!
    expect(response).to have_http_status(:ok)
    expect(attributes).to include("approved" => false, "blocked_reason" => "MOTIVO-SECRETO")
    blocked = shop.reload.attributes

    expect(ShopMailer).not_to receive(:approved)
    [ "approve", "disapprove" ].each do |action|
      expect { post "/super_admins/shops/#{shop.id}/#{action}", headers: admin }
        .not_to have_broadcasted_to("shop_status_#{shop.id}")

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json).to eq("error" => "Loja bloqueada. Desbloqueie antes.")
    end
    expect(shop.reload.attributes).to eq(blocked)

    patch "/super_admins/shops/#{shop.id}/unblock", headers: admin
    expect(response).to have_http_status(:ok)
    expect(attributes).to include("approved" => true, "blocked_at" => nil, "blocked_reason" => nil)

    login("dono@example.com")
    expect(response).to have_http_status(:ok)
  end

  it "tira a pendente bloqueada das pendentes no dashboard" do
    shop.update!(approved: false, approved_at: nil)
    pending_count = -> { get("/super_admins/dashboard", headers: admin) && json.dig("shops", "pending_approval") }

    expect { block! }.to change { pending_count.call }.by(-1)
  end

  it "grava o indicador" do
    referrer = create(:shop, approved: true)

    patch "/super_admins/shops/#{shop.id}/referrer", headers: admin, params: { referrer_shop_id: referrer.id }, as: :json

    expect(response).to have_http_status(:ok)
    expect(attributes["referred_by"]).to eq("id" => referrer.id, "name" => referrer.name)
  end

  it "lista o dono de menor id sem consultar dono loja por loja" do
    create(:user, shop: shop)
    owner.update!(name: "Primeiro")
    3.times { create(:user) }
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?('FROM "users"') }

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      get "/super_admins/shops", headers: admin
    end

    listed = json["data"].find { |item| item["id"] == shop.id.to_s }
    expect(listed.dig("attributes", "owner", "name")).to eq("Primeiro")
    expect(queries.size).to eq(1)

    post "/super_admins/shops/#{shop.id}/impersonate", headers: admin
    expect(json.dig("data", "id")).to eq(owner.id.to_s)
  end

  describe "loja bloqueada" do
    let(:employee) { create(:user, shop: shop, role: :employee, password: "123456", email: "func@example.com", permissions: [ "app.access", "orders.view", "pdv.manage" ]) }
    let(:courier) { create(:user, shop: shop, role: :delivery_man, password: "123456", email: "moto@example.com") }
    let!(:order) { create(:order, shop: shop) }

    before do
      employee
      courier
      shop.update!(name: "Bloqueada Teste")
    end

    it "recusa o login de dono, funcionário e entregador sem mostrar o motivo" do
      block!

      [ owner, employee, courier ].each do |user|
        login(user.email)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(json["error"]).to eq("Sua loja está bloqueada. Fale com o suporte da Versa.")
        expect(response.body).not_to include("MOTIVO-SECRETO")
      end
    end

    it "fecha sessão já aberta, leitura e lançamento de pedido e a área do entregador" do
      sessions = { owner: bearer(user: owner), employee: bearer(user: employee), courier: bearer(user: courier) }
      block!
      requests = [
        -> { get "/orders", headers: sessions[:owner] },
        -> { get "/orders/#{order.id}", headers: sessions[:employee] },
        -> { post "/orders", headers: sessions[:owner], params: { order: { shop_id: shop.id } }, as: :json },
        -> { get "/delivery/orders", headers: sessions[:courier] }
      ]

      expect do
        requests.each do |request|
          request.call

          expect(response).to have_http_status(:forbidden)
          expect(json).to include("code" => "SHOP_UNAUTHORIZED", "blocked" => true)
          expect(response.body).not_to include("MOTIVO-SECRETO")
        end
      end.not_to change(Order, :count)
    end

    it "loja só desativada continua respondendo blocked: false" do
      shop.update!(approved: false)

      get "/orders", headers: bearer(user: owner)

      expect(json).to include("code" => "SHOP_UNAUTHORIZED", "blocked" => false,
                              "error" => "Sua loja ainda não foi aprovada ou foi desativada.")
    end

    it "recusa pedido do site, imediato e agendado, sem gravar" do
      shop.update!(scheduling_mode: :delivery_and_pickup)
      product = create(:catalog_item, catalog_group: create(:catalog_group, shop: shop), item_type: :unit, price: 30, price_with_discount: nil)
      ShopPaymentConfig.create!(shop: shop, cash: true)
      block!

      [ nil, 1.day.from_now.iso8601 ].each do |scheduled_for|
        expect do
          post "/orders", as: :json, params: { order: {
            shop_id: shop.id, withdrawal: true, payment_method: "cash", customer_name: "Ana", scheduled_for: scheduled_for,
            items: [ { catalog_item_id: product.id, quantity: 1 } ]
          } }
        end.not_to change(Order, :count)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(json["error"]).to include("disponível para pedidos")
      end
    end

    it "some do catálogo, do link antigo e da lista pública" do
      old_slug = shop.slug
      shop.update!(slug: "link-novo")
      block!

      [ "link-novo", old_slug ].each do |slug|
        get "/customers/shops/#{slug}"

        expect(response).to have_http_status(:forbidden)
        expect(response.body).not_to include("MOTIVO-SECRETO")
      end

      get "/customers/shops"
      expect(json["data"].map { |item| item["id"] }).not_to include("link-novo")
    end

    it "deixa o super admin entrar no painel, mas não lançar pedido" do
      block!

      post "/super_admins/shops/#{shop.id}/impersonate", headers: admin
      session = { "Authorization" => "Bearer #{json['token']}" }

      get "/orders", headers: session
      expect(response).to have_http_status(:ok)
      get "/orders/#{order.id}", headers: session
      expect(response).to have_http_status(:ok)

      expect do
        post "/orders", headers: session, params: { order: { withdrawal: true, payment_method: "cash", items: [] } }, as: :json
      end.not_to change(Order, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "ignora o código de indicação dela no cadastro" do
      block!
      new_shop = create(:shop)

      Shops::Interactors::LinkReferrer.call(shop: new_shop, referral_code: shop.referral_code)

      expect(new_shop.reload.referred_by_shop).to be_nil
    end
  end
end
