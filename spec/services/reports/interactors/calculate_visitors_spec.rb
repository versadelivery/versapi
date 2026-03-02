require "rails_helper"

RSpec.describe Reports::Interactors::CalculateVisitors do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has visitor events" do
      let(:visit1) { create(:ahoy_visit) }
      let(:visit2) { create(:ahoy_visit) }
      let(:visit3) { create(:ahoy_visit, visitor_token: visit1.visitor_token) }

      before do
        create(:ahoy_event, visit: visit1, name: "catalog_view", properties: { "shop_id" => shop.id.to_s }, time: Time.current)
        create(:ahoy_event, visit: visit2, name: "catalog_view", properties: { "shop_id" => shop.id.to_s }, time: Time.current)
        create(:ahoy_event, visit: visit3, name: "catalog_view", properties: { "shop_id" => shop.id.to_s }, time: 1.day.ago)

        create(:order, shop: shop, total_price: 100.0, paid_at: Time.current, status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns breakdown with daily data" do
        expect(service.breakdown).to be_an(Array)
        expect(service.breakdown.length).to be > 0
      end

      it "counts unique visitors in summary" do
        expect(service.summary[:total_unique_visitors]).to eq(2)
      end

      it "counts total orders in summary" do
        expect(service.summary[:total_orders]).to eq(1)
      end

      it "calculates conversion rate" do
        expect(service.summary[:conversion_rate_percentage]).to eq(50.0)
      end
    end

    context "when shop has no visitor events" do
      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns zero visitors in summary" do
        expect(service.summary[:total_unique_visitors]).to eq(0)
      end

      it "returns zero conversion rate" do
        expect(service.summary[:conversion_rate_percentage]).to eq(0.0)
      end
    end

    context "when events are from another shop" do
      let(:other_shop) { create(:shop) }
      let(:visit) { create(:ahoy_visit) }

      before do
        create(:ahoy_event, visit: visit, name: "catalog_view", properties: { "shop_id" => other_shop.id.to_s }, time: Time.current)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "excludes events from other shops" do
        expect(service.summary[:total_unique_visitors]).to eq(0)
      end
    end

    context "with missing params" do
      it "fails when shop is nil" do
        result = described_class.call(shop: nil, start_date: "2026-01-01", end_date: "2026-01-31")
        expect(result.success?).to be false
      end

      it "fails when start_date is blank" do
        result = described_class.call(shop: shop, start_date: "", end_date: "2026-01-31")
        expect(result.success?).to be false
      end

      it "fails when end_date is blank" do
        result = described_class.call(shop: shop, start_date: "2026-01-01", end_date: "")
        expect(result.success?).to be false
      end
    end
  end
end
