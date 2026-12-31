require "rails_helper"

RSpec.describe "Multiloja Branches, 3-Shop Limit and Independent Cloning", type: :request do
  let!(:group) { create(:shop_group, name: "Pizzaria Matriz", slug: "pizzaria-matriz") }
  let!(:shop_1) do
    create(:shop, group: group, name: "Matriz", slug: "matriz", approved: true, status: :published,
                  address: "Rua Matriz, 10", cellphone: "85999990001", header_color: "#112233")
  end
  let!(:master) { create(:user, group: group, shop: shop_1, role: :owner) }
  let!(:super_admin) { create(:super_admin) }

  def headers
    { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(user: master).token}", "X-Shop-Id" => shop_1.id.to_s }
  end

  describe "GET/PUT /group" do
    it "updates group name and slug and rejects reserved slugs" do
      put "/group", params: { group: { name: "Nova Marca", slug: "admin" } }, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)

      put "/group", params: { group: { name: "Nova Marca", slug: "nova-marca" } }, headers: headers
      expect(response).to have_http_status(:ok)
      expect(group.reload.slug).to eq("nova-marca")
      # Old slug still resolves via FriendlyId history
      expect(ShopGroup.friendly.find("pizzaria-matriz")).to eq(group)
    end
  end

  describe "3 automatic shops + 4th pending approval rule" do
    it "auto-approves up to 3 non-archived shops and requires SuperAdmin approval for the 4th" do
      post "/group/shops", params: { shop: { name: "Filial 2", slug: "filial-2", address: "Rua 2, 20" } }, headers: headers
      expect(response).to have_http_status(:created)
      body2 = JSON.parse(response.body)
      expect(body2["requires_approval"]).to be(false)
      expect(body2.dig("data", "attributes", "approved")).to be(true)
      expect(body2.dig("data", "attributes", "status")).to eq("draft")

      post "/group/shops", params: { shop: { name: "Filial 3", slug: "filial-3", address: "Rua 3, 30" } }, headers: headers
      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)["requires_approval"]).to be(false)

      expect {
        post "/group/shops", params: { shop: { name: "Filial 4", slug: "filial-4", address: "Rua 4, 40" } }, headers: headers
      }.to have_enqueued_mail(ShopMailer, :new_registration).with(anything, super_admin)

      expect(response).to have_http_status(:created)
      body4 = JSON.parse(response.body)
      expect(body4["requires_approval"]).to be(true)
      expect(body4.dig("data", "attributes", "approved")).to be(false)
      expect(body4.dig("data", "attributes", "status")).to eq("draft")

      shop_4_id = body4.dig("data", "attributes", "id")

      # Cannot publish unapproved 4th branch
      patch "/group/shops/#{shop_4_id}/status", params: { status: "published" }, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["code"]).to eq("SHOP_NOT_APPROVED")

      # Archiving shop 2 frees a slot for automatic approval
      shop_2_id = body2.dig("data", "attributes", "id")
      patch "/group/shops/#{shop_2_id}/status", params: { status: "archived" }, headers: headers
      expect(response).to have_http_status(:ok)

      # Reorder works
      patch "/group/shops/reorder", params: { shop_ids: [ shop_4_id, shop_1.id ] }, headers: headers
      expect(response).to have_http_status(:ok)
      expect(Shop.find(shop_4_id).display_order).to eq(0)
      expect(shop_1.reload.display_order).to eq(1)
    end
  end

  describe "Independent branch cloning" do
    before do
      delivery_config = create(:shop_delivery_config,
        shop: shop_1,
        delivery_fee_kind: :per_km,
        latitude: -3.77,
        longitude: -38.61,
        location_address: "Rua Matriz, 10",
        max_delivery_distance_km: 10
      )
      delivery_config.shop_delivery_distance_tiers.create!(min_km: 0, max_km: 5, amount: 8.0)
      neighborhood = delivery_config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 5.0)

      ShopPaymentConfig.create!(
        shop: shop_1,
        cash: true,
        credit: true,
        asaas_pix: true,
        asaas_api_key: "secret_asaas_key",
        asaas_webhook_token: "secret_webhook",
        pix_key: "pix@matriz.com",
        pix_key_otp: "123456",
        payment_methods_order: %w[credit cash]
      )

      schedule = shop_1.shop_working_schedules.create!(name: "Principal", active: true)
      schedule.days.create!(day_of_week: 1, active: true, open: "08:00", close: "22:00")

      create(:shop_order_flow_config, shop: shop_1, statuses: %w[received accepted in_preparation delivered])
      create(:shop_printer_config, shop: shop_1, desktop_last_seen_at: Time.current, mobile_bluetooth_last_seen_at: Time.current, desktop_version: "1.2.3")

      category = create(:catalog_category, shop: shop_1, name: "Pizzas")
      ingredient = create(:ingredient, shop: shop_1, name: "Queijo")
      comp_group = CatalogComplementGroup.create!(shop: shop_1, name: "Bordas")
      comp_group.catalog_complement_options.create!(name: "Catupiry", price: 6.0)
      cat_group = create(:catalog_group, shop: shop_1, catalog_category: category, name: "Tradicionais")

      item = create(:catalog_item,
        catalog_group: cat_group,
        name: "Calabresa",
        price: 45.0,
        step_images_enabled: true,
        free_delivery_enabled: true,
        free_delivery_scope: :selected_neighborhoods,
        free_delivery_neighborhood_ids: [ neighborhood.id ]
      )
      item.catalog_item_extras.create!(name: "Bacon", price: 5.0)
      item.catalog_item_prepare_methods.create!(name: "Bem assada")
      step = item.catalog_item_steps.create!(name: "Tamanho", required: true)
      option = step.catalog_item_step_options.create!(name: "Grande", price: 10.0)
      option.image.attach(
        io: File.open(Rails.root.join("spec/fixtures/files/test_image.jpg")),
        filename: "test_image.jpg",
        content_type: "image/jpeg"
      )
      item.catalog_complement_groups << comp_group
      item.ingredients << ingredient

      # Operational data that MUST NOT be cloned
      create(:order, shop: shop_1, total_price: 50.0)
      create(:cash_register, shop: shop_1)
      create(:coupon, shop: shop_1, code: "PROMO10")
      create(:table, shop: shop_1, number: 1)
    end

    it "clones catalog and operational configs independently without copying secrets or live operations" do
      post "/group/shops", params: {
        shop: {
          name: "Filial Aldeota",
          slug: "aldeota",
          address: "Av Santos Dumont, 500",
          clone_from_shop_id: shop_1.id
        }
      }, headers: headers

      expect(response).to have_http_status(:created)
      cloned = Shop.find(JSON.parse(response.body).dig("data", "attributes", "id"))

      # Delivery config cloned WITHOUT location coordinates, WITH tiers & neighborhoods
      expect(cloned.shop_delivery_config.delivery_fee_kind).to eq("per_km")
      expect(cloned.shop_delivery_config.latitude).to be_nil
      expect(cloned.shop_delivery_config.longitude).to be_nil
      expect(cloned.shop_delivery_config.location_address).to be_nil
      expect(cloned.shop_delivery_config.shop_delivery_distance_tiers.count).to eq(1)
      expect(cloned.shop_delivery_config.shop_delivery_neighborhoods.pluck(:name)).to eq([ "Centro" ])

      # Payment config cloned WITHOUT secrets
      expect(cloned.shop_payment_config.payment_methods_order).to eq(%w[credit cash])
      expect(cloned.shop_payment_config.asaas_pix).to be(false)
      expect(cloned.shop_payment_config.asaas_api_key).to be_nil
      expect(cloned.shop_payment_config.asaas_webhook_token).to be_nil
      expect(cloned.shop_payment_config.pix_key_otp).to be_nil

      # Printer config cloned WITHOUT connection timestamps/version
      expect(cloned.shop_printer_config.desktop_last_seen_at).to be_nil
      expect(cloned.shop_printer_config.mobile_bluetooth_last_seen_at).to be_nil
      expect(cloned.shop_printer_config.desktop_version).to be_nil

      # Schedules & order flow cloned
      expect(cloned.shop_working_schedules.first.days.count).to eq(1)
      expect(cloned.shop_order_flow_config.statuses).to eq(%w[received accepted in_preparation delivered])

      # Catalog fully cloned & remapped to cloned shop's own records
      expect(cloned.catalog_categories.pluck(:name)).to eq([ "Pizzas" ])
      expect(cloned.catalog_groups.pluck(:name)).to eq([ "Tradicionais" ])
      expect(cloned.catalog_items.count).to eq(1)
      cloned_item = cloned.catalog_items.first
      expect(cloned_item.shop_id).to eq(cloned.id)
      expect(cloned_item.step_images_enabled).to be(true)
      expect(cloned_item.catalog_item_extras.pluck(:name)).to eq([ "Bacon" ])
      expect(cloned_item.catalog_item_prepare_methods.pluck(:name)).to eq([ "Bem assada" ])
      cloned_option = cloned_item.catalog_item_steps.first.catalog_item_step_options.first
      source_option = shop_1.catalog_items.first.catalog_item_steps.first.catalog_item_step_options.first
      expect(cloned_option.name).to eq("Grande")
      expect(cloned_option.image).to be_attached
      expect(cloned_option.image.blob).to eq(source_option.image.blob)
      expect(cloned_item.catalog_complement_groups.first.shop_id).to eq(cloned.id)
      expect(cloned_item.ingredients.first.shop_id).to eq(cloned.id)
      expect(cloned_item.free_delivery_neighborhoods.first.shop_delivery_config_id).to eq(cloned.shop_delivery_config.id)

      # Live operational data NOT copied
      expect(cloned.orders.count).to eq(0)
      expect(cloned.cash_registers.count).to eq(0)
      expect(cloned.coupons.count).to eq(0)
      expect(cloned.tables.count).to eq(0)

      # Independence: changing price on cloned item does not affect source shop
      cloned_item.update!(price: 59.90)
      expect(shop_1.catalog_items.first.reload.price).to eq(45.0)
    end
  end
end
