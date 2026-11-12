require "rails_helper"

RSpec.describe Shop, "scheduling settings" do
  let(:zone) { ActiveSupport::TimeZone["America/Sao_Paulo"] }

  it "does not allow scheduling by default (existing shops are unchanged)" do
    shop = create(:shop)

    expect(shop).to be_scheduling_disabled
    expect(shop.scheduling_allows?(false)).to be false
    expect(shop.scheduling_allows?(true)).to be false
    expect(shop).to have_attributes(scheduling_min_lead_minutes: 30, scheduling_max_days: 7, scheduling_slot_minutes: 30)
  end

  describe "#scheduling_allows?" do
    it "follows the chosen mode" do
      shop = build(:shop)

      shop.scheduling_mode = :delivery_and_pickup
      expect([ shop.scheduling_allows?(false), shop.scheduling_allows?(true) ]).to eq([ true, true ])

      shop.scheduling_mode = :delivery_only
      expect([ shop.scheduling_allows?(false), shop.scheduling_allows?(true) ]).to eq([ true, false ])

      shop.scheduling_mode = :pickup_only
      expect([ shop.scheduling_allows?(false), shop.scheduling_allows?(true) ]).to eq([ false, true ])
    end
  end

  describe "validations" do
    let(:shop) { build(:shop) }

    it "accepts the documented limits" do
      shop.assign_attributes(scheduling_min_lead_minutes: 30, scheduling_max_days: 30, scheduling_slot_minutes: 5)

      expect(shop).to be_valid
    end

    it "refuses less than 30 minutes of minimum notice" do
      shop.scheduling_min_lead_minutes = 29

      expect(shop).not_to be_valid
    end

    it "refuses more than 30 days of maximum advance, or less than 1" do
      shop.scheduling_max_days = 31
      expect(shop).not_to be_valid

      shop.scheduling_max_days = 0
      expect(shop).not_to be_valid
    end

    it "refuses an interval under 5 minutes" do
      shop.scheduling_slot_minutes = 4

      expect(shop).not_to be_valid
    end

    it "refuses a minimum notice that is not smaller than the maximum advance" do
      shop.assign_attributes(scheduling_max_days: 1, scheduling_min_lead_minutes: 1440)

      expect(shop).not_to be_valid
    end
  end

  describe "#open_at? / #is_closed?" do
    let(:shop) { create(:shop) }
    let(:schedule) { create(:shop_working_schedule, :active, shop: shop) }

    before do
      create(:shop_working_schedule_day, shop_working_schedule: schedule, day_of_week: 4, active: true, open: "08:00", close: "22:00")
    end

    it "answers for any instant in Brasília time, whatever the zone of the given time" do
      thursday_noon_utc = Time.utc(2026, 11, 12, 15, 0) # 12:00 em Brasília
      thursday_night_utc = Time.utc(2026, 11, 13, 2, 0) # 23:00 de quinta em Brasília

      expect(shop.open_at?(thursday_noon_utc)).to be true
      expect(shop.open_at?(thursday_night_utc)).to be false
    end

    it "keeps #is_closed? equal to the negation of #open_at? now" do
      allow(Time).to receive(:current).and_return(zone.local(2026, 11, 12, 12, 0))
      expect(shop.is_closed?).to be false

      allow(Time).to receive(:current).and_return(zone.local(2026, 11, 12, 23, 0))
      expect(shop.is_closed?).to be true
    end
  end
end
