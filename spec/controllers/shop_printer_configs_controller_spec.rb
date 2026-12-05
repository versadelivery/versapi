require "rails_helper"

RSpec.describe ShopPrinterConfigsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    token = Auth::Jwt::EncodeToken.call(user: user).token
    request.headers["Authorization"] = "Bearer #{token}"
  end

  it "creates and returns the default configuration" do
    expect { get :show }.to change(ShopPrinterConfig, :count).by(1)
    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "attributes")).to include(
      "summary_automation" => "manual", "desktop_connected" => false, "mobile_bluetooth_connected" => false
    )
  end

  it "returns the connection status of an active consumer" do
    create(:shop_printer_config, shop: shop, mobile_bluetooth_last_seen_at: Time.current)

    get :show

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).dig("data", "attributes")).to include(
      "desktop_connected" => false, "mobile_bluetooth_connected" => true
    )
  end

  it "updates the printing configuration" do
    put :update, params: {
      shop_printer_config: {
        summary_enabled: true,
        summary_automation: "automatic",
        summary_font_size: "large",
        complete_enabled: false,
        complete_automation: "manual",
        complete_font_size: "medium"
      }
    }

    expect(response).to have_http_status(:ok)
    expect(shop.reload.shop_printer_config.summary_font_size).to eq("large")
  end

  it "rejects invalid values" do
    put :update, params: { shop_printer_config: { summary_automation: "silent" } }
    expect(response).to have_http_status(:unprocessable_entity)
  end
end
