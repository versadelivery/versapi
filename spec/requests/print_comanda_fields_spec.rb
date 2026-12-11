require "rails_helper"

RSpec.describe "Comanda print fields, requested weight, and change_for", type: :request do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:token) { Auth::Jwt::EncodeToken.call(user: user).token }
  let(:headers) { { "Authorization" => "Bearer #{token}" } }
  let(:group) { create(:catalog_group, shop: shop) }

  before do
    allow_any_instance_of(Shop).to receive(:is_closed?).and_return(false)
    ShopPaymentConfig.create!(
      shop: shop,
      cash: true, cash_pdv: true,
      credit: true, credit_pdv: true,
      manual_pix: true, manual_pix_pdv: true,
      allow_split_payment: true
    )
    create(:shop_delivery_config, :fixed, shop: shop, amount: 0, minimum_order_value: 0)
  end

  describe "CatalogItem print_name and step description / include_in_print" do
    it "saves, serializes, and duplicates print_name, step description, and include_in_print" do
      post "/catalog_items", headers: headers, params: {
        name: "Pizzas 1 Sabor - Média",
        print_name: "Pizza Média",
        catalog_group_id: group.id,
        item_type: "unit",
        price: 25.99,
        catalog_item_steps_attributes: [
          {
            name: "Sabor",
            description: "Escolha seu sabor favorito",
            print_label: "Sabor",
            include_in_print: true,
            required: true,
            catalog_item_step_options_attributes: [ { name: "Mista", price: 0 } ]
          },
          {
            name: "Embalagem promocional",
            description: "Informativo interno",
            print_label: "0",
            include_in_print: false,
            required: false,
            catalog_item_step_options_attributes: [ { name: "Padrão", price: 0 } ]
          }
        ]
      }

      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      attrs = body.dig("data", "attributes")
      expect(attrs["print_name"]).to eq("Pizza Média")
      steps = attrs.dig("steps", "data")
      expect(steps[0]["attributes"]).to include(
        "name" => "Sabor",
        "description" => "Escolha seu sabor favorito",
        "include_in_print" => true
      )
      expect(steps[1]["attributes"]).to include(
        "name" => "Embalagem promocional",
        "include_in_print" => false
      )

      item_id = body.dig("data", "id")
      post "/catalog_items/#{item_id}/duplicate", headers: headers
      expect(response).to have_http_status(:created)
      dup_attrs = JSON.parse(response.body).dig("data", "attributes")
      expect(dup_attrs["print_name"]).to eq("Pizza Média")
      expect(dup_attrs.dig("steps", "data", 0, "attributes", "description")).to eq("Escolha seu sabor favorito")
      expect(dup_attrs.dig("steps", "data", 1, "attributes", "include_in_print")).to be(false)
    end
  end

  describe "Order requested_weight preservation and PrintJobsController#next payload" do
    let(:weighed_item) do
      create(:catalog_item,
             catalog_group: group,
             name: "Frango Inteiro",
             print_name: "Frango",
             item_type: :weight_per_kg,
             price: 20.0,
             price_with_discount: nil,
             measure_interval: 0.5,
             min_weight: 0.5,
             max_weight: 10.0)
    end
    let(:step_item) do
      item = create(:catalog_item, catalog_group: group, name: "Pizza Catálogo", print_name: "Pizza Impressão", item_type: :unit, price: 30.0, price_with_discount: nil)
      step = create(:catalog_item_step, catalog_item: item, name: "Sabor", description: "Escolha um sabor", include_in_print: false, required: true)
      create(:catalog_item_step_option, catalog_item_step: step, name: "Calabresa", price: 0)
      item
    end

    it "keeps requested_weight when staff adjusts real weight and returns layout blocks in print_jobs/next" do
      step = step_item.catalog_item_steps.first
      opt = step.catalog_item_step_options.first

      post "/orders", headers: headers, params: {
        order: {
          shop_id: shop.id,
          withdrawal: true,
          payment_method: "cash",
          change_for: "100.00",
          customer_name: "Ana",
          items: [
            { catalog_item_id: weighed_item.id, quantity: 1, weight: 1.5 },
            {
              catalog_item_id: step_item.id,
              quantity: 1,
              steps: [ { catalog_item_step_id: step.id, catalog_item_step_option_id: opt.id } ]
            }
          ]
        }
      }

      expect(response).to have_http_status(:created)
      order = Order.find(JSON.parse(response.body)["order_id"])
      weighed_oi = order.order_items.find_by!(catalog_item: weighed_item)
      expect(weighed_oi.requested_weight.to_f).to eq(1.5)
      expect(weighed_oi.weight.to_f).to eq(1.5)

      patch "/orders/#{order.id}/edit", headers: headers, params: {
        order: {
          items: [ { id: weighed_oi.id, weight: 1.62, weight_confirmed: true } ]
        }
      }

      expect(response).to have_http_status(:ok)
      weighed_oi.reload
      expect(weighed_oi.requested_weight.to_f).to eq(1.5)
      expect(weighed_oi.weight.to_f).to eq(1.62)

      config = shop.shop_printer_config || shop.create_shop_printer_config!
      config.update!(summary_enabled: true, complete_enabled: true, desktop_last_seen_at: Time.current)

      post "/orders/#{order.id}/print_jobs", headers: headers, params: { receipt_mode: "summary" }
      expect(response).to have_http_status(:created)

      get "/print_jobs/next", headers: headers, params: { consumer: "desktop" }
      expect(response).to have_http_status(:ok)
      payload = JSON.parse(response.body)
      expect(payload.dig("receipt_options", "blocks", "item_prepare", "inverted")).to be(true)
      expect(payload.dig("receipt_options", "blocks", "shop_name", "enabled")).to be(false)

      serialized_items = payload.dig("order", "data", "attributes", "items", "data")
      w_attrs = serialized_items.find { |i| i.dig("attributes", "print_name") == "Frango" }["attributes"]
      expect(w_attrs["requested_weight"].to_f).to eq(1.5)
      expect(w_attrs["weight"].to_f).to eq(1.62)

      s_attrs = serialized_items.find { |i| i.dig("attributes", "print_name") == "Pizza Impressão" }["attributes"]
      expect(s_attrs.dig("selected_steps", 0, "include_in_print")).to be(false)
    end
  end

  describe "Order change_for (troco)" do
    let(:item) { create(:catalog_item, catalog_group: group, name: "Hambúrguer", item_type: :unit, price: 30.0, price_with_discount: nil) }

    it "persists change_for on cash orders and rejects values lower than total" do
      post "/orders", headers: headers, params: {
        order: {
          shop_id: shop.id, withdrawal: true, payment_method: "cash", change_for: "50.00",
          customer_name: "João", items: [ { catalog_item_id: item.id, quantity: 1 } ]
        }
      }
      expect(response).to have_http_status(:created)
      order = Order.find(JSON.parse(response.body)["order_id"])
      expect(order.change_for.to_f).to eq(50.0)
      expect(order.change_amount.to_f).to eq(20.0)

      get "/orders/#{order.id}", headers: headers
      expect(JSON.parse(response.body).dig("data", "attributes", "change_for").to_f).to eq(50.0)

      post "/orders", headers: headers, params: {
        order: {
          shop_id: shop.id, withdrawal: true, payment_method: "cash", change_for: "20.00",
          customer_name: "João", items: [ { catalog_item_id: item.id, quantity: 1 } ]
        }
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "ignores change_for on non-cash orders" do
      post "/orders", headers: headers, params: {
        order: {
          shop_id: shop.id, withdrawal: true, payment_method: "manual_pix", change_for: "100.00",
          customer_name: "Maria", items: [ { catalog_item_id: item.id, quantity: 1 } ]
        }
      }
      expect(response).to have_http_status(:created)
      order = Order.find(JSON.parse(response.body)["order_id"])
      expect(order.change_for).to be_nil
    end

    it "validates change_for against the cash portion on split payments" do
      post "/orders", headers: headers, params: {
        order: {
          shop_id: shop.id, withdrawal: true,
          payments: [ { payment_method: "credit", amount: 20 }, { payment_method: "cash", amount: 40 } ],
          change_for: "50.00",
          customer_name: "Carlos", items: [ { catalog_item_id: item.id, quantity: 2 } ]
        }
      }
      expect(response).to have_http_status(:created)
      order = Order.find(JSON.parse(response.body)["order_id"])
      expect(order.change_for.to_f).to eq(50.0)
      expect(order.change_amount.to_f).to eq(10.0)

      post "/orders", headers: headers, params: {
        order: {
          shop_id: shop.id, withdrawal: true,
          payments: [ { payment_method: "credit", amount: 20 }, { payment_method: "cash", amount: 40 } ],
          change_for: "30.00",
          customer_name: "Carlos", items: [ { catalog_item_id: item.id, quantity: 2 } ]
        }
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "clears change_for when payment changes away from cash or items grow past stale change_for" do
      post "/orders", headers: headers, params: {
        order: {
          shop_id: shop.id, withdrawal: true, payment_method: "cash", change_for: "50.00",
          customer_name: "Lúcia", items: [ { catalog_item_id: item.id, quantity: 1 } ]
        }
      }
      order = Order.find(JSON.parse(response.body)["order_id"])
      oi = order.order_items.first

      patch "/orders/#{order.id}/edit", headers: headers, params: {
        order: { items: [ { id: oi.id, quantity: 2 } ] }
      }
      expect(response).to have_http_status(:ok)
      expect(order.reload.total_price.to_f).to eq(60.0)
      expect(order.change_for).to be_nil

      patch "/orders/#{order.id}", headers: headers, params: {
        order: { payment_method: "cash", change_for: "100.00" }
      }
      expect(response).to have_http_status(:ok)
      expect(order.reload.change_for.to_f).to eq(100.0)

      patch "/orders/#{order.id}", headers: headers, params: {
        order: { payment_method: "manual_pix" }
      }
      expect(response).to have_http_status(:ok)
      expect(order.reload.change_for).to be_nil
    end
  end
end
