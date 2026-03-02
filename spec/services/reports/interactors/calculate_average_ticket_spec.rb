require "rails_helper"

RSpec.describe Reports::Interactors::CalculateAverageTicket do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "with daily granularity (default)" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-05", status: :delivered)
        create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-05", status: :delivered)
        create(:order, shop: shop, total_price: 150.0, paid_at: "2026-02-10", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns correct summary" do
        expect(service.summary[:total_orders]).to eq(3)
        expect(service.summary[:gross_revenue]).to eq(450.0)
        expect(service.summary[:average_ticket]).to eq(150.0)
      end

      it "returns daily breakdown for each day" do
        expect(service.breakdown.length).to eq(28)
      end

      it "calculates daily average ticket correctly" do
        feb_5 = service.breakdown.find { |d| d[:period] == "2026-02-05" }
        expect(feb_5[:orders]).to eq(2)
        expect(feb_5[:revenue]).to eq(300.0)
        expect(feb_5[:average_ticket]).to eq(150.0)
      end

      it "returns zero average for days without orders" do
        feb_1 = service.breakdown.find { |d| d[:period] == "2026-02-01" }
        expect(feb_1[:orders]).to eq(0)
        expect(feb_1[:average_ticket]).to eq(0.0)
      end
    end

    context "with weekly granularity" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-02", status: :delivered)
        create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-09", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28", granularity: "weekly")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns weekly breakdown" do
        expect(service.breakdown.length).to be >= 4
      end

      it "includes labels with date ranges" do
        expect(service.breakdown.first[:label]).to match(%r{\d{2}/\d{2} - \d{2}/\d{2}})
      end
    end

    context "with monthly granularity" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-01-15", status: :delivered)
        create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-15", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-01-01", end_date: "2026-02-28", granularity: "monthly")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns monthly breakdown" do
        expect(service.breakdown.length).to eq(2)
      end

      it "includes month labels" do
        labels = service.breakdown.map { |b| b[:label] }
        expect(labels).to include("Jan/26", "Fev/26")
      end

      it "calculates monthly averages correctly" do
        jan = service.breakdown.find { |b| b[:label] == "Jan/26" }
        expect(jan[:average_ticket]).to eq(100.0)
      end
    end

    context "when cancelled orders are excluded" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
        create(:order, shop: shop, total_price: 500.0, paid_at: "2026-02-10", status: :cancelled)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "excludes cancelled orders" do
        expect(service.summary[:total_orders]).to eq(1)
        expect(service.summary[:gross_revenue]).to eq(100.0)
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

    context "when end_date is missing" do
      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: nil)
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("fim")
      end
    end
  end
end
