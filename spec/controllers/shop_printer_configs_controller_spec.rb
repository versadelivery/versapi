require "rails_helper"

RSpec.describe ShopPrinterConfigsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    token = Auth::Jwt::EncodeToken.call(user: user).token
    request.headers["Authorization"] = "Bearer #{token}"
  end

  it "creates and returns the default configuration with layout_config" do
    expect { get :show }.to change(ShopPrinterConfig, :count).by(1)
    expect(response).to have_http_status(:ok)
    attrs = JSON.parse(response.body).dig("data", "attributes")
    expect(attrs).to include(
      "summary_automation" => "manual",
      "desktop_connected" => false,
      "mobile_bluetooth_connected" => false
    )
    expect(attrs.dig("layout_config", "complete", "shop_name", "enabled")).to be(true)
    expect(attrs.dig("layout_config", "summary", "item_prepare", "inverted")).to be(true)
  end

  it "returns the connection status of an active consumer" do
    create(:shop_printer_config, shop: shop, mobile_bluetooth_last_seen_at: Time.current)

    get :show

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "attributes")).to include(
      "desktop_connected" => false, "mobile_bluetooth_connected" => true, "desktop_update_required" => false
    )
  end

  it "flags desktop_update_required when an outdated desktop connector was seen" do
    create(:shop_printer_config, shop: shop, print_target: "desktop", desktop_last_seen_at: Time.current, desktop_version: "1.1.42")

    get :show

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "attributes")).to include(
      "desktop_connected" => true,
      "desktop_version" => "1.1.42",
      "desktop_update_required" => true,
      "min_desktop_connector_version" => ShopPrinterConfig.min_desktop_connector_version
    )
  end

  it "updates the printing configuration and per-via layout blocks independently" do
    put :update, params: {
      shop_printer_config: {
        summary_enabled: true,
        summary_automation: "automatic",
        summary_font_size: "small",
        complete_enabled: true,
        complete_automation: "manual",
        complete_font_size: "medium",
        layout_config: {
          summary: {
            item_total_price: { enabled: true, bold: true, centered: true, font_size: "medium" },
            item_prepare: { enabled: true, bold: true, inverted: false, centered: false, font_size: "small" }
          },
          complete: {
            shop_cnpj: { enabled: false, bold: false, inverted: false, centered: true, font_size: "medium" }
          },
          whatsapp: {
            shop_cnpj: { enabled: false, bold: false, inverted: false, centered: false, font_size: "medium" },
            item_prepare: { enabled: true, bold: true, inverted: false, centered: false, font_size: "medium" }
          }
        }
      }
    }

    expect(response).to have_http_status(:ok)
    config = shop.reload.shop_printer_config
    expect(config.summary_font_size).to eq("small")
    expect(config.resolved_layout_config.dig("summary", "item_total_price")).to include("enabled" => true, "bold" => true, "centered" => false)
    expect(config.resolved_layout_config.dig("summary", "item_prepare")).to include("inverted" => false, "font_size" => "small")
    expect(config.resolved_layout_config.dig("complete", "shop_cnpj", "enabled")).to be(false)
    expect(config.complete_show_cnpj).to be(false)
    expect(config.resolved_layout_config.dig("complete", "item_prepare", "inverted")).to be(false)
    expect(config.resolved_layout_config.dig("whatsapp", "shop_cnpj", "enabled")).to be(false)
    expect(config.resolved_layout_config.dig("whatsapp", "item_prepare", "bold")).to be(true)
  end

  describe "large font on item blocks" do
    def save(layout = nil, **attrs)
      attrs[:layout_config] = layout if layout
      put :update, params: { shop_printer_config: attrs }
    end

    def block(key = "item_name", via = "complete")
      shop.shop_printer_config.reload.blocks_for(via)[key]
    end

    before do
      large = { item_name: { font_size: "large" }, item_extras: { font_size: "large" } }
      save({ complete: large, summary: large }, supports_large_font: true)
    end

    it "saves and returns large, only for this shop" do
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("data", "attributes", "layout_config", "summary", "item_name", "font_size")).to eq("large")
      expect(create(:shop_printer_config).blocks_for("complete")["item_name"]["font_size"]).to eq("medium")
    end

    it "lets a screen that knows large change it to medium or small" do
      save({ complete: { item_name: { font_size: "medium" } }, summary: { item_name: { font_size: "small" } } }, supports_large_font: true)

      expect(block["font_size"]).to eq("medium")
      expect(block("item_name", "summary")["font_size"]).to eq("small")
    end

    it "keeps large when an older app saves medium, changes something else or omits the block" do
      save({ complete: { item_name: { font_size: "medium", bold: true } } })
      expect(block).to include("font_size" => "large", "bold" => true)
      expect(block("item_extras")["font_size"]).to eq("large")

      save({ complete: { shop_name: { enabled: false } } })
      expect(block["font_size"]).to eq("large")

      save(print_target: "mobile_bluetooth")
      expect(block["font_size"]).to eq("large")
      expect(block("item_name", "summary")["font_size"]).to eq("large")
    end

    it "lets an older app choose small" do
      save({ complete: { item_name: { font_size: "small" } } })

      expect(block["font_size"]).to eq("small")
    end

    it "keeps medium on a block that was never large" do
      save({ complete: { item_prepare: { font_size: "medium" } } })

      expect(block("item_prepare")["font_size"]).to eq("medium")
    end

    it "rejects large outside item blocks and on the old per-via columns, saving nothing" do
      [ { layout_config: { complete: { shop_name: { font_size: "large" } } } },
        { layout_config: { whatsapp: { item_name: { font_size: "large" } } } },
        { layout_config: { complete: { item_name: { font_size: "huge" } } } },
        { summary_font_size: "large" },
        { complete_font_size: "large" } ].each do |attrs|
        put :update, params: { shop_printer_config: attrs.merge(supports_large_font: true) }

        expect(response).to have_http_status(:unprocessable_entity), attrs.inspect
      end
      expect(block["font_size"]).to eq("large")
      expect(block("shop_name")["font_size"]).to eq("medium")
    end
  end

  it "rejects invalid values and large font size" do
    put :update, params: { shop_printer_config: { summary_automation: "silent" } }
    expect(response).to have_http_status(:unprocessable_entity)

    put :update, params: {
      shop_printer_config: {
        layout_config: { complete: { shop_name: { font_size: "large" } } }
      }
    }
    expect(response).to have_http_status(:unprocessable_entity)
  end
end
