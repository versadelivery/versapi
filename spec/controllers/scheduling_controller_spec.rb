require "rails_helper"

RSpec.describe SchedulingController, type: :controller do
  include ActiveSupport::Testing::TimeHelpers

  let(:zone) { ActiveSupport::TimeZone["America/Sao_Paulo"] }
  let(:shop) { create(:shop, approved: true, scheduling_mode: :delivery_and_pickup) }

  around do |example|
    travel_to(zone.local(2026, 11, 12, 10, 0)) { example.run }
  end

  before do
    schedule = create(:shop_working_schedule, :active, shop: shop)
    (0..6).each do |wday|
      create(:shop_working_schedule_day, shop_working_schedule: schedule, day_of_week: wday, active: true, open: "08:00", close: "22:00")
    end
  end

  def body
    JSON.parse(response.body)["data"]
  end

  describe "GET #slots (public)" do
    it "lists the days and times in Brasília time, without login" do
      get :slots, params: { shop_id: shop.id }

      expect(response).to have_http_status(:ok)
      expect(body).to include("mode" => "delivery_and_pickup", "allowed" => true, "timezone" => "America/Sao_Paulo",
                              "min_lead_minutes" => 30, "max_days" => 7, "slot_minutes" => 30)
      first_day = body["days"].first
      expect(first_day["date"]).to eq("2026-11-12")
      expect(first_day["slots"].first).to eq("2026-11-12T10:30:00-03:00")
      expect(body["days"].last["date"]).to eq("2026-11-19")
    end

    it "finds the shop by slug too" do
      get :slots, params: { shop_id: shop.slug }

      expect(response).to have_http_status(:ok)
    end

    it "returns no days when scheduling is off (default)" do
      shop.update!(scheduling_mode: :disabled)

      get :slots, params: { shop_id: shop.id }

      expect(body).to include("allowed" => false, "days" => [])
    end

    it "returns no days for the order type the mode does not allow" do
      shop.update!(scheduling_mode: :pickup_only)

      get :slots, params: { shop_id: shop.id, withdrawal: "false" }
      expect(body).to include("allowed" => false, "days" => [])

      get :slots, params: { shop_id: shop.id, withdrawal: "true" }
      expect(body["allowed"]).to be true
      expect(body["days"]).not_to be_empty
    end

    it "does not expose demand data to the public" do
      get :slots, params: { shop_id: shop.id }

      expect(body["popular_dates"]).to eq([])
    end

    it "returns 404 for an unknown shop" do
      get :slots, params: { shop_id: 0 }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "popular dates (shop staff)" do
    let(:user) { create(:user, shop: shop) }

    before do
      request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}"
      busy = zone.local(2026, 11, 14, 12, 0)
      quiet = zone.local(2026, 11, 13, 12, 0)
      2.times { create(:order, shop: shop, status: :received, scheduled_for: busy) }
      create(:order, shop: shop, status: :received, scheduled_for: quiet)
      create(:order, shop: shop, status: :accepted, scheduled_for: busy, scheduled_released_at: Time.current)
    end

    it "ranks the dates with more pending scheduled orders first" do
      get :slots

      expect(body["popular_dates"]).to eq([ { "date" => "2026-11-14", "count" => 2 }, { "date" => "2026-11-13", "count" => 1 } ])
    end
  end
end
