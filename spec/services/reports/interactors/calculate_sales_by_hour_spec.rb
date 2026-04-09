require "rails_helper"

RSpec.describe Reports::Interactors::CalculateSalesByHour do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has orders at different hours" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10 11:30:00", status: :delivered)
        create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-10 11:45:00", status: :delivered)
        create(:order, shop: shop, total_price: 150.0, paid_at: "2026-02-10 18:00:00", status: :delivered)
        create(:order, shop: shop, total_price: 80.0, paid_at: "2026-02-15 18:30:00", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns data for all 24 hours" do
        expect(service.data.length).to eq(24)
      end

      it "groups orders by hour correctly" do
        hour_11 = service.data.find { |d| d[:hour] == 11 }
        expect(hour_11[:orders]).to eq(2)
        expect(hour_11[:revenue]).to eq(300.0)
      end

      it "aggregates multiple days into same hour" do
        hour_18 = service.data.find { |d| d[:hour] == 18 }
        expect(hour_18[:orders]).to eq(2)
        expect(hour_18[:revenue]).to eq(230.0)
      end

      it "returns zero for hours without orders" do
        hour_3 = service.data.find { |d| d[:hour] == 3 }
        expect(hour_3[:orders]).to eq(0)
        expect(hour_3[:revenue]).to eq(0.0)
      end

      it "includes labels in correct format" do
        hour_11 = service.data.find { |d| d[:hour] == 11 }
        expect(hour_11[:label]).to eq("11h - 12h")
      end

      it "calculates percentages" do
        total_pct = service.data.sum { |d| d[:order_percentage] }
        expect(total_pct).to be_within(0.5).of(100.0)
      end

      it "returns summary with peak hour" do
        expect(service.summary[:total_orders]).to eq(4)
        expect(service.summary[:total_revenue]).to eq(530.0)
        expect(service.summary[:peak_hour]).to be_present
      end
    end

    context "when cancelled orders are excluded" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10 12:00:00", status: :delivered)
        create(:order, shop: shop, total_price: 500.0, paid_at: "2026-02-10 12:30:00", status: :cancelled)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "excludes cancelled orders" do
        expect(service.summary[:total_orders]).to eq(1)
      end
    end

    context "when shop has no orders" do
      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns all hours with zero" do
        expect(service.data.all? { |d| d[:orders] == 0 }).to be true
      end

      it "returns nil peak hour" do
        expect(service.summary[:peak_hour]).to be_nil
      end
    end

    context "when shop is nil" do
      subject(:service) do
        described_class.call(shop: nil, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when start_date is missing" do
      subject(:service) do
        described_class.call(shop: shop, start_date: nil, end_date: "2026-02-28")
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("início")
      end
    end
  end
end
