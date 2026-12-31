require "rails_helper"

RSpec.describe "Multiloja Public Storefront, Group Customers and SuperAdmin", type: :request do
  let!(:group) { create(:shop_group, name: "Casa do Sertanejo", slug: "casadosertanejo") }
  let!(:shop_1) do
    create(:shop, group: group, name: "Granja Lisboa", slug: "granja-lisboa", approved: true, status: :published,
                  display_order: 0, address: "Rua A, 100", cellphone: "85999990001")
  end
  let!(:shop_2) do
    create(:shop, group: group, name: "Aldeota", slug: "aldeota", approved: true, status: :published,
                  display_order: 1, address: "Av B, 200", cellphone: "85999990001")
  end
  let!(:shop_paused) do
    create(:shop, group: group, name: "Unidade Pausada", slug: "pausada", approved: true, status: :paused,
                  display_order: 2, address: "Rua C, 300", cellphone: "85999990001")
  end
  let!(:shop_draft) do
    create(:shop, group: group, name: "Unidade Rascunho", slug: "rascunho", approved: true, status: :draft,
                  display_order: 3, address: "Rua D, 400", cellphone: "85999990001")
  end
  let!(:shop_archived) do
    create(:shop, group: group, name: "Unidade Arquivada", slug: "arquivada", approved: true, status: :archived,
                  display_order: 4, address: "Rua E, 500", cellphone: "85999990001")
  end
  let!(:master) { create(:user, group: group, shop: shop_1, role: :owner) }

  before do
    [ shop_1, shop_2, shop_paused ].each do |s|
      sched = s.shop_working_schedules.create!(name: "24h", active: true)
      (0..6).each { |d| sched.days.create!(day_of_week: d, active: true, open: "00:00", close: "23:59") }
      ShopPaymentConfig.create!(shop: s, cash: true) unless s.shop_payment_config
    end

    cfg1 = create(:shop_delivery_config, shop: shop_1, delivery_fee_kind: :per_km, latitude: -3.77, longitude: -38.61, max_delivery_distance_km: 15)
    cfg1.shop_delivery_distance_tiers.create!(min_km: 0, max_km: 5, amount: 6.0)
    cfg1.shop_delivery_distance_tiers.create!(min_km: 5, max_km: 15, amount: 12.0)

    cfg2 = create(:shop_delivery_config, shop: shop_2, delivery_fee_kind: :per_km, latitude: -3.73, longitude: -38.50, max_delivery_distance_km: 15)
    cfg2.shop_delivery_distance_tiers.create!(min_km: 0, max_km: 5, amount: 7.0)
    cfg2.shop_delivery_distance_tiers.create!(min_km: 5, max_km: 15, amount: 14.0)

    create(:shop_delivery_config, shop: shop_paused, delivery_fee_kind: :fixed, amount: 5.0)
  end

  describe "GET /customers/groups/:group_slug" do
    it "lists only published approved unblocked shops ordered by display_order" do
      get "/customers/groups/casadosertanejo"

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["single_shop"]).to be(false)
      expect(body["published_shops"].map { |s| s["slug"] }).to eq(%w[granja-lisboa aldeota])
    end

    it "returns single_shop: true when group has only 1 published shop" do
      shop_2.update!(status: :paused)
      get "/customers/groups/casadosertanejo"

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["single_shop"]).to be(true)
      expect(body["published_shops"].map { |s| s["slug"] }).to eq([ "granja-lisboa" ])
    end

    it "returns 403 GROUP_SUSPENDED when group is suspended" do
      group.update!(status: :suspended)
      get "/customers/groups/casadosertanejo"

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)["code"]).to eq("GROUP_SUSPENDED")
    end
  end

  describe "GET /customers/groups/:group_slug/shops/:shop_slug" do
    it "returns 200 with shop_paused: false for published shop" do
      get "/customers/groups/casadosertanejo/shops/granja-lisboa"

      expect(response).to have_http_status(:ok)
      attrs = JSON.parse(response.body).dig("data", "attributes")
      expect(attrs["shop_paused"]).to be(false)
      expect(attrs["published_shops_count"]).to eq(2)
      expect(attrs["is_multishop"]).to be(true)
      expect(attrs["group_slug"]).to eq("casadosertanejo")
    end

    it "returns 200 with shop_paused: true for paused shop" do
      get "/customers/groups/casadosertanejo/shops/pausada"

      expect(response).to have_http_status(:ok)
      attrs = JSON.parse(response.body).dig("data", "attributes")
      expect(attrs["shop_paused"]).to be(true)
    end

    it "returns 404 SHOP_NOT_FOUND for draft and archived shops" do
      get "/customers/groups/casadosertanejo/shops/rascunho"
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_NOT_FOUND")

      get "/customers/groups/casadosertanejo/shops/arquivada"
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_NOT_FOUND")
    end

    it "returns 403 SHOP_BLOCKED for blocked shop" do
      shop_1.update!(blocked_at: Time.current, blocked_reason: "Interno", approved: false)
      get "/customers/groups/casadosertanejo/shops/granja-lisboa"

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_BLOCKED")
      expect(response.body).not_to include("Interno")
    end
  end

  describe "POST /customers/groups/:group_slug/nearest_shops and geocoding with group_slug" do
    it "sorts published shops by distance without login and marks the closest as nearest" do
      provider = instance_double(Geo::Providers::Osm)
      allow(Geo::Provider).to receive(:current).and_return(provider)
      allow(provider).to receive(:route) do |origin:, destination:|
        if origin.first.round(2) == -3.77
          Geo::Route.new(distance_km: 2.5, duration_minutes: 10)
        else
          Geo::Route.new(distance_km: 9.0, duration_minutes: 25)
        end
      end

      post "/customers/groups/casadosertanejo/nearest_shops", params: { latitude: -3.76, longitude: -38.60 }

      expect(response).to have_http_status(:ok)
      shops = JSON.parse(response.body)["shops"]
      expect(shops.map { |s| s["slug"] }).to eq(%w[granja-lisboa aldeota])
      expect(shops[0]).to include("nearest" => true, "distance_km" => 2.5, "delivery_fee" => 6.0, "out_of_range" => false)
      expect(shops[1]).to include("nearest" => false, "distance_km" => 9.0, "delivery_fee" => 14.0, "out_of_range" => false)
    end

    it "accepts group_slug on GET /geocoding/autocomplete" do
      provider = instance_double(Geo::Providers::Osm)
      allow(Geo::Provider).to receive(:current).and_return(provider)
      allow(provider).to receive(:autocomplete).with(text: "Rua Teste", bias: [ -3.75, -38.555 ]).and_return([
        Geo::Place.new(label: "Rua Teste, Fortaleza", street: "Rua Teste", latitude: -3.76, longitude: -38.60)
      ])

      get "/geocoding/autocomplete", params: { q: "Rua Teste", group_slug: "casadosertanejo" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"].first["street"]).to eq("Rua Teste")
    end
  end

  describe "Order creation status guards" do
    let!(:paused_group) { create(:catalog_group, shop: shop_paused) }
    let!(:paused_item) { create(:catalog_item, catalog_group: paused_group, price: 20.0) }
    let!(:draft_group) { create(:catalog_group, shop: shop_draft) }
    let!(:draft_item) { create(:catalog_item, catalog_group: draft_group, price: 20.0) }

    it "rejects orders on paused shop with 422 SHOP_PAUSED and on draft shop with 422 SHOP_UNAVAILABLE" do
      post "/orders", params: {
        order: {
          shop_id: shop_paused.id,
          withdrawal: true,
          payment_method: "cash",
          customer_name: "Cliente",
          customer_phone: "85999998888",
          items: [ { catalog_item_id: paused_item.id, quantity: 1 } ]
        }
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_PAUSED")

      post "/orders", params: {
        order: {
          shop_id: shop_draft.id,
          withdrawal: true,
          payment_method: "cash",
          customer_name: "Cliente",
          customer_phone: "85999998888",
          items: [ { catalog_item_id: draft_item.id, quantity: 1 } ]
        }
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_UNAVAILABLE")
    end
  end

  describe "Group-scoped customers, shared addresses and consolidated order history" do
    let!(:other_group) { create(:shop_group, name: "Outra Rede", slug: "outra-rede") }
    let!(:other_shop) { create(:shop, group: other_group, name: "Outra", slug: "outra", approved: true, status: :published) }

    it "allows the same email/cellphone in different groups and shares login, addresses and orders across branches of the same group" do
      post "/customers/register", params: {
        group_slug: group.slug,
        customer: { name: "Maria", email: "maria@teste.com", cellphone: "85991112222", password: "password123" }
      }
      expect(response).to have_http_status(:created)
      token_group1 = JSON.parse(response.body)["token"]
      customer_group1 = Customer.find(JSON.parse(response.body).dig("customer", "id"))

      # Same email/phone in another group succeeds!
      post "/customers/register", params: {
        group_slug: other_group.slug,
        customer: { name: "Maria", email: "maria@teste.com", cellphone: "85991112222", password: "password123" }
      }
      expect(response).to have_http_status(:created)
      expect(Customer.where(email: "maria@teste.com").count).to eq(2)

      # Address saved in shop_1 is returned when checking out on shop_2 (same group)
      CustomerAddress.create!(customer: customer_group1, group: group, shop: shop_1, address: "Rua das Flores", number: "42", neighborhood: "Centro", is_default: true)
      get "/customers/orders/last_order_info", params: { phone: "85991112222", shop_id: shop_2.id }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("address", "address")).to eq("Rua das Flores")

      # Orders from both branches appear in consolidated history with branch info
      o1 = create(:order, shop: shop_1, customer: customer_group1)
      o2 = create(:order, shop: shop_2, customer: customer_group1)

      get "/customers/orders", params: { group_slug: group.slug }, headers: { "Authorization" => "Bearer #{token_group1}" }
      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data.map { |d| d["id"].to_i }).to match_array([ o1.id, o2.id ])
      shop_slugs = data.map { |d| d.dig("attributes", "shop", "data", "attributes", "slug") }
      expect(shop_slugs).to match_array(%w[granja-lisboa aldeota])
      expect(data.first.dig("attributes", "is_multishop")).to be(true)
    end
  end

  describe "SuperAdmin Multiloja endpoints" do
    let!(:super_admin) { create(:super_admin) }
    let(:sa_headers) { { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(super_admin: super_admin).token}" } }

    it "lists groups, flags pending_branch_approval, keeps 4th branch in draft on approve, and impersonates into chosen branch" do
      pending_branch = create(:shop, group: group, name: "Filial 4", slug: "filial-4", approved: false, status: :draft, address: "Rua 4", cellphone: "85999990001")

      get "/super_admins/groups", headers: sa_headers
      expect(response).to have_http_status(:ok)
      groups_data = JSON.parse(response.body)["data"]
      g_row = groups_data.find { |g| g["id"] == group.id }
      expect(g_row["shops"].map { |s| s["slug"] }).to include("granja-lisboa", "aldeota", "filial-4")
      f4_row = g_row["shops"].find { |s| s["id"] == pending_branch.id }
      expect(f4_row["pending_branch_approval"]).to be(true)

      get "/super_admins/shops", headers: sa_headers
      expect(response).to have_http_status(:ok)
      shop_row = JSON.parse(response.body)["data"].find { |d| d["id"].to_i == pending_branch.id }
      expect(shop_row.dig("attributes", "pending_branch_approval")).to be(true)
      expect(shop_row.dig("attributes", "group_slug")).to eq("casadosertanejo")

      # Approving 4th branch sets approved: true but keeps status: draft
      post "/super_admins/shops/#{pending_branch.id}/approve", headers: sa_headers
      expect(response).to have_http_status(:ok)
      expect(pending_branch.reload.approved?).to be(true)
      expect(pending_branch.status).to eq("draft")

      # Impersonating shop_2 returns token of group master + active_shop_id: shop_2.id
      post "/super_admins/shops/#{shop_2.id}/impersonate", headers: sa_headers
      expect(response).to have_http_status(:ok)
      imp_body = JSON.parse(response.body)
      expect(imp_body["active_shop_id"]).to eq(shop_2.id)
      expect(imp_body.dig("data", "attributes", "active_shop_id")).to eq(shop_2.id)
      expect(imp_body["token"]).to be_present
    end
  end
end
