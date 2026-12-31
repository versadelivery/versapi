require "rails_helper"

RSpec.describe "Multiloja Auth, X-Shop-Id Isolation and Role Permissions", type: :request do
  let!(:group) { create(:shop_group, name: "Casa do Sertanejo", slug: "casadosertanejo") }
  let!(:shop_a) do
    create(:shop, group: group, name: "Unidade Centro", slug: "centro", approved: true, status: :published, display_order: 0, address: "Rua A, 10", cellphone: "85999990001")
  end
  let!(:shop_b) do
    create(:shop, group: group, name: "Unidade Sul", slug: "sul", approved: true, status: :published, display_order: 1, address: "Rua B, 20", cellphone: "85999990001")
  end
  let!(:other_group) { create(:shop_group, name: "Outro Comercio", slug: "outro-comercio") }
  let!(:other_shop) do
    create(:shop, group: other_group, name: "Outra Loja", slug: "outra-loja", approved: true, status: :published, address: "Rua C, 30", cellphone: "85988880001")
  end

  let!(:master) { create(:user, group: group, shop: shop_a, role: :owner, password: "password123") }
  let!(:manager_a) { create(:user, group: group, shop: shop_a, role: :manager, password: "password123") }
  let!(:employee_a) do
    create(:user, group: group, shop: shop_a, role: :employee, permissions: [ "app.access", "orders.view", "orders.manage" ], password: "password123")
  end

  def auth_headers(user, shop_id: nil)
    token = Auth::Jwt::EncodeToken.call(user: user).token
    headers = { "Authorization" => "Bearer #{token}" }
    headers["X-Shop-Id"] = shop_id.to_s if shop_id.present?
    headers
  end

  describe "POST /login and GET /auth/me" do
    it "returns full multiloja payload on login for master" do
      post "/login", params: { email: master.email, password: "password123" }

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["token"]).to be_present
      attrs = body.dig("data", "attributes")
      expect(attrs["is_master"]).to be(true)
      expect(attrs["active_shop_id"]).to eq(shop_a.id)
      expect(attrs["group"]).to include(
        "id" => group.id,
        "slug" => "casadosertanejo",
        "name" => "Casa do Sertanejo",
        "max_auto_shops" => 3,
        "active_shops_count" => 2
      )
      expect(attrs["accessible_shops"].map { |s| s["id"] }).to eq([ shop_a.id, shop_b.id ])
      expect(attrs.dig("shop", "data", "attributes", "published_shops_count")).to eq(2)
      expect(attrs.dig("shop", "data", "attributes", "is_multishop")).to be(true)
    end

    it "returns active context for X-Shop-Id on GET /auth/me" do
      get "/auth/me", headers: auth_headers(master, shop_id: shop_b.id)

      expect(response).to have_http_status(:ok)
      attrs = JSON.parse(response.body).dig("data", "attributes")
      expect(attrs["active_shop_id"]).to eq(shop_b.id)
      expect(attrs.dig("shop", "data", "attributes", "id")).to eq(shop_b.id)
    end

    it "falls back safely to default accessible shop when X-Shop-Id is omitted" do
      get "/shops", headers: auth_headers(master)

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("data", "attributes", "id")).to eq(shop_a.id)
    end
  end

  describe "X-Shop-Id server-side isolation" do
    let!(:order_a) { create(:order, shop: shop_a, customer_name: "Cliente A") }
    let!(:order_b) { create(:order, shop: shop_b, customer_name: "Cliente B") }

    it "allows master to switch between shops in the same group and isolates orders" do
      get "/orders", headers: auth_headers(master, shop_id: shop_a.id)
      expect(response).to have_http_status(:ok)
      ids_a = JSON.parse(response.body)["data"].map { |o| o["id"].to_i }
      expect(ids_a).to eq([ order_a.id ])

      get "/orders", headers: auth_headers(master, shop_id: shop_b.id)
      expect(response).to have_http_status(:ok)
      ids_b = JSON.parse(response.body)["data"].map { |o| o["id"].to_i }
      expect(ids_b).to eq([ order_b.id ])
    end

    it "returns 403 SHOP_ACCESS_DENIED when master forces X-Shop-Id of another group" do
      get "/orders", headers: auth_headers(master, shop_id: other_shop.id)

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_ACCESS_DENIED")
    end

    it "returns 403 SHOP_ACCESS_DENIED when manager of shop A forces X-Shop-Id of shop B" do
      get "/orders", headers: auth_headers(manager_a, shop_id: shop_a.id)
      expect(response).to have_http_status(:ok)

      get "/orders", headers: auth_headers(manager_a, shop_id: shop_b.id)
      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_ACCESS_DENIED")
    end

    it "returns 403 SHOP_ACCESS_DENIED when employee of shop A forces X-Shop-Id of shop B" do
      get "/orders", headers: auth_headers(employee_a, shop_id: shop_b.id)

      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_ACCESS_DENIED")
    end

    it "isolates PrintJobsController#next by X-Shop-Id and shop_id query param" do
      create(:shop_printer_config, shop: shop_a, print_target: "desktop")
      create(:shop_printer_config, shop: shop_b, print_target: "desktop")
      job_a = create(:print_job, shop: shop_a, order: order_a, status: "pending")
      job_b = create(:print_job, shop: shop_b, order: order_b, status: "pending")

      get "/print_jobs/next", params: { consumer: "desktop", shop_id: shop_b.id }, headers: auth_headers(master)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["id"]).to eq(job_b.id)

      get "/print_jobs/next", params: { consumer: "desktop", shop_id: shop_b.id }, headers: auth_headers(manager_a)
      expect(response).to have_http_status(:forbidden)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_ACCESS_DENIED")

      get "/print_jobs/next", params: { consumer: "desktop" }, headers: auth_headers(manager_a, shop_id: shop_a.id)
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["id"]).to eq(job_a.id)
    end
  end

  describe "Role hierarchy and master-only endpoints" do
    it "blocks manager and employee from billing, referrals, and branch management" do
      [ manager_a, employee_a ].each do |non_master|
        headers = auth_headers(non_master, shop_id: shop_a.id)

        get "/monthly_charges", headers: headers
        expect(response).to have_http_status(:forbidden)

        get "/shop_billing_configs", headers: headers
        expect(response).to have_http_status(:forbidden)

        get "/referrals", headers: headers
        expect(response).to have_http_status(:forbidden)

        get "/commissions", headers: headers
        expect(response).to have_http_status(:forbidden)

        get "/commission_payouts", headers: headers
        expect(response).to have_http_status(:forbidden)

        get "/shop_reseller_config", headers: headers
        expect(response).to have_http_status(:forbidden)

        put "/group", params: { group: { name: "Hack" } }, headers: headers
        expect(response).to have_http_status(:forbidden)

        post "/group/shops", params: { shop: { name: "Filial Hack", slug: "filial-hack" } }, headers: headers
        expect(response).to have_http_status(:forbidden)
      end
    end

    it "allows manager to create employee and delivery_man on own shop, but blocks manager/owner or multi-shop" do
      headers = auth_headers(manager_a, shop_id: shop_a.id)

      post "/users", params: {
        user: { name: "Novo Caixa", email: "caixa@loja.com", password: "password123", role: "employee", permissions: [ "app.access", "pdv.manage" ] }
      }, headers: headers
      expect(response).to have_http_status(:created)

      post "/users", params: {
        user: { name: "Novo Motoboy", email: "moto@loja.com", password: "password123", role: "delivery_man" }
      }, headers: headers
      expect(response).to have_http_status(:created)

      post "/users", params: {
        user: { name: "Outro Gerente", email: "gerente2@loja.com", password: "password123", role: "manager" }
      }, headers: headers
      expect(response).to have_http_status(:forbidden)

      post "/users", params: {
        user: { name: "Outro Master", email: "master2@loja.com", password: "password123", role: "owner" }
      }, headers: headers
      expect(response).to have_http_status(:forbidden)

      post "/users", params: {
        user: { name: "Multi Func", email: "multi@loja.com", password: "password123", role: "employee", shop_ids: [ shop_a.id, shop_b.id ] }
      }, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it "allows master to create multi-shop employee and rejects manager with 2 shops" do
      headers = auth_headers(master, shop_id: shop_a.id)

      post "/users", params: {
        user: { name: "Multi Func", email: "multifunc@loja.com", password: "password123", role: "employee", shop_ids: [ shop_a.id, shop_b.id ] }
      }, headers: headers
      expect(response).to have_http_status(:created)
      attrs = JSON.parse(response.body).dig("data", "attributes")
      expect(attrs["shop_ids"]).to match_array([ shop_a.id, shop_b.id ])

      post "/users", params: {
        user: { name: "Gerente Invalido", email: "gerenteinv@loja.com", password: "password123", role: "manager", shop_ids: [ shop_a.id, shop_b.id ] }
      }, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
