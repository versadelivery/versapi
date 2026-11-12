require "rails_helper"

RSpec.describe Scheduling::Slots do
  let(:zone) { ActiveSupport::TimeZone["America/Sao_Paulo"] }
  # Quinta-feira, 12/11/2026, 10:00 em Brasília
  let(:now) { zone.local(2026, 11, 12, 10, 0) }
  let(:shop) { create(:shop, approved: true, scheduling_mode: :delivery_and_pickup) }
  let(:schedule) { create(:shop_working_schedule, :active, shop: shop) }

  def open_days(days, open: "08:00", close: "22:00", **extra)
    days.each do |wday|
      create(:shop_working_schedule_day, shop_working_schedule: schedule, day_of_week: wday, active: true,
                                         open: open, close: close, **extra)
    end
  end

  def slots(**options)
    described_class.for_shop(shop.reload, now: now, **options)
  end

  describe "working hours" do
    before { open_days(0..6) }

    it "offers only times from now + minimum notice up to the last slot before closing" do
      thursday = slots.select { |slot| slot.to_date == now.to_date }

      expect(thursday.first).to eq(zone.local(2026, 11, 12, 10, 30))
      expect(thursday.last).to eq(zone.local(2026, 11, 12, 21, 30))
    end

    it "never offers a time the shop is closed (cross-check with Shop#open_at?)" do
      shop.update!(scheduling_max_days: 7, scheduling_slot_minutes: 15)

      expect(slots).to be_present
      expect(slots).to all(satisfy { |slot| shop.reload.open_at?(slot) })
    end

    it "does not offer anything on a day the shop does not open" do
      schedule.days.find_by(day_of_week: 5).update!(active: false)

      expect(slots.map(&:wday)).not_to include(5)
    end

    it "respects a longer minimum notice" do
      shop.update!(scheduling_min_lead_minutes: 120)

      expect(slots.first).to eq(zone.local(2026, 11, 12, 12, 0))
    end

    it "stops at the maximum advance" do
      shop.update!(scheduling_max_days: 2)

      expect(slots.last).to be <= now + 2.days
      expect(slots.last.to_date).to eq(zone.local(2026, 11, 14).to_date)
    end

    it "uses the configured interval counted from the opening time" do
      shop.update!(scheduling_slot_minutes: 90)

      friday = slots.select { |slot| slot.to_date == zone.local(2026, 11, 13).to_date }
      expect(friday.map { |slot| slot.strftime("%H:%M") }.first(3)).to eq(%w[08:00 09:30 11:00])
    end

    it "supports the 5 minute interval" do
      shop.update!(scheduling_slot_minutes: 5)

      thursday = slots.select { |slot| slot.to_date == now.to_date }
      expect(thursday.first(3).map { |slot| slot.strftime("%H:%M") }).to eq(%w[10:30 10:35 10:40])
    end

    it "returns the times sorted, in Brasília time, with the -03:00 offset" do
      expect(slots).to eq(slots.sort)
      expect(slots.first.iso8601).to end_with("-03:00")
    end
  end

  describe "two periods in the same day (lunch break)" do
    before { open_days(0..6, open: "08:00", close: "12:00", second_open: "14:00", second_close: "22:00") }

    it "skips the break between periods" do
      friday = slots.select { |slot| slot.to_date == zone.local(2026, 11, 13).to_date }.map { |slot| slot.strftime("%H:%M") }

      expect(friday).to include("11:30", "14:00")
      expect(friday).not_to include("12:00", "12:30", "13:00", "13:30")
    end
  end

  describe "period that crosses midnight" do
    before { open_days([ 5 ], open: "18:00", close: "02:00") }

    it "keeps offering after midnight, up to the last slot before closing" do
      times = slots.map { |slot| slot.strftime("%a %H:%M") }

      expect(times).to include("Fri 23:30", "Sat 00:00", "Sat 01:30")
      expect(times).not_to include("Sat 02:00")
    end

    it "agrees with Shop#open_at? after midnight" do
      saturday_early = zone.local(2026, 11, 14, 1, 30)

      expect(shop.reload.open_at?(saturday_early)).to be true
      expect(described_class.valid?(shop, saturday_early, now: now)).to be true
    end
  end

  describe ".valid?" do
    before { open_days(0..6) }

    it "accepts an offered time, including one given in UTC (time zone)" do
      utc = Time.utc(2026, 11, 12, 21, 0) # 18:00 em Brasília

      expect(described_class.valid?(shop.reload, utc, now: now)).to be true
    end

    it "refuses a time off the interval grid" do
      expect(described_class.valid?(shop.reload, zone.local(2026, 11, 12, 18, 10), now: now)).to be false
    end

    it "refuses a time with seconds" do
      expect(described_class.valid?(shop.reload, zone.local(2026, 11, 12, 18, 0, 30), now: now)).to be false
    end

    it "refuses a time too close to now, in the past, beyond the horizon or outside opening hours" do
      expect(described_class.valid?(shop.reload, zone.local(2026, 11, 12, 10, 0), now: now)).to be false
      expect(described_class.valid?(shop, zone.local(2026, 11, 12, 9, 0), now: now)).to be false
      expect(described_class.valid?(shop, zone.local(2026, 11, 25, 12, 0), now: now)).to be false
      expect(described_class.valid?(shop, zone.local(2026, 11, 13, 23, 0), now: now)).to be false
    end
  end

  describe "legacy weekly configuration (no working schedule)" do
    it "falls back to shop_schedule_config" do
      config = shop.create_shop_schedule_config!
      config.update!(friday_active: true, friday_open: "10:00", friday_close: "14:00")

      friday = slots.select { |slot| slot.to_date == zone.local(2026, 11, 13).to_date }.map { |slot| slot.strftime("%H:%M") }
      expect(friday.first).to eq("10:00")
      expect(friday.last).to eq("13:30")
    end

    it "offers nothing when the shop has no hours at all" do
      expect(slots).to eq([])
    end
  end
end
