require "rails_helper"

RSpec.describe ShopScheduleConfigs::Interactors::Update do
  let(:shop) { create(:shop, approved: true) }
  let!(:shop_schedule_config) { ShopScheduleConfig.create!(shop: shop) }

  describe "#call" do
    context "when updating active days" do
      let(:params) { { "monday_active" => true, "tuesday_active" => false } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "updates the schedule config" do
        service
        expect(shop_schedule_config.reload.monday_active).to be true
        expect(shop_schedule_config.reload.tuesday_active).to be false
      end

      it "returns the updated shop_schedule_config" do
        expect(service.shop_schedule_config).to eq(shop_schedule_config)
      end
    end

    context "when updating with time string params" do
      let(:params) { { "monday_open" => "08:00", "monday_close" => "18:00" } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "parses the time strings" do
        service
        config = shop_schedule_config.reload
        expect(config.monday_open).to be_a(Time)
        expect(config.monday_close).to be_a(Time)
      end
    end

    context "when params are empty" do
      let(:params) { {} }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end
    end

    context "when an active working schedule exists" do
      let!(:working_schedule) { create(:shop_working_schedule, :with_days, :active, shop: shop) }
      let(:params) do
        {
          "monday_active" => true,
          "monday_open" => "07:00",
          "monday_close" => "11:00",
          "monday_second_open" => "14:00",
          "monday_second_close" => "17:00"
        }
      end

      it "keeps the active schedule in sync" do
        described_class.call(shop: shop, params: params)
        monday = working_schedule.days.find_by(day_of_week: 1)

        expect(monday).to be_active
        expect(monday.open.strftime("%H:%M")).to eq("07:00")
        expect(monday.close.strftime("%H:%M")).to eq("11:00")
        expect(monday.second_open.strftime("%H:%M")).to eq("14:00")
        expect(monday.second_close.strftime("%H:%M")).to eq("17:00")
      end
    end
  end
end
