require "rails_helper"

RSpec.describe PrintJobsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    create(:shop_printer_config, shop: shop, print_target: "mobile_bluetooth")
    token = Auth::Jwt::EncodeToken.call(user: user).token
    request.headers["Authorization"] = "Bearer #{token}"
  end

  describe "GET #next" do
    it "does not claim automatic jobs created before the mobile session" do
      old_job = create(:print_job, shop: shop, source: "automatic", created_at: 2.days.ago)
      session_started_at = 1.minute.ago
      current_job = create(:print_job, shop: shop, source: "automatic", created_at: Time.current)

      get :next, params: { consumer: "mobile_bluetooth", created_after: session_started_at.iso8601 }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["id"]).to eq(current_job.id)
      expect(old_job.reload.status).to eq("pending")
      expect(current_job.reload.status).to eq("processing")
    end

    it "claims pending manual jobs after the mobile service restarts" do
      job = create(:print_job, shop: shop, source: "manual", created_at: 10.seconds.ago)

      get :next, params: { consumer: "mobile_bluetooth", created_after: Time.current.iso8601 }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["id"]).to eq(job.id)
      expect(job.reload.status).to eq("processing")
    end

    it "rejects an invalid session timestamp without claiming a job" do
      job = create(:print_job, shop: shop)

      get :next, params: { consumer: "mobile_bluetooth", created_after: "not-a-date" }

      expect(response).to have_http_status(:bad_request)
      expect(job.reload.status).to eq("pending")
    end

    it "delivers large item blocks to the connector, keeping the job font size" do
      shop.shop_printer_config.update!(print_target: "desktop", layout_config: { "complete" => { "item_name" => { "font_size" => "large" } } })
      create(:print_job, shop: shop, source: "manual", receipt_mode: "complete")

      get :next, params: { consumer: "desktop", version: "1.1.57" }

      body = JSON.parse(response.body)
      expect(body.dig("receipt_options", "blocks", "item_name", "font_size")).to eq("large")
      expect(body["font_size"]).to be_in(%w[small medium])
    end

    it "records desktop connector version from params or header and clears update flag" do
      config = shop.shop_printer_config
      config.update!(print_target: "desktop")

      get :next, params: { consumer: "desktop" }
      expect(response).to have_http_status(:no_content)
      expect(response.headers["X-Min-Connector-Version"]).to eq(ShopPrinterConfig.min_desktop_connector_version)
      expect(config.reload.desktop_update_required?).to be(true)

      get :next, params: { consumer: "desktop", version: "1.1.57" }
      expect(response).to have_http_status(:no_content)
      expect(response.headers["X-Min-Connector-Version"]).to eq(ShopPrinterConfig.min_desktop_connector_version)
      expect(config.reload.desktop_version).to eq("1.1.57")
      expect(config.desktop_update_required?).to be(false)
    end

    it "returns X-Min-Connector-Version header when delivering a desktop print job and omits it for mobile_bluetooth" do
      get :next, params: { consumer: "mobile_bluetooth" }
      expect(response).to have_http_status(:no_content)
      expect(response.headers["X-Min-Connector-Version"]).to be_nil

      config = shop.shop_printer_config
      config.update!(print_target: "desktop")
      job = create(:print_job, shop: shop, source: "manual")

      get :next, params: { consumer: "desktop", version: "1.1.57" }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["id"]).to eq(job.id)
      expect(response.headers["X-Min-Connector-Version"]).to eq(ShopPrinterConfig.min_desktop_connector_version)
    end
  end
end
