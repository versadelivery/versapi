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
  end
end
