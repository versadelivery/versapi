require "rails_helper"

RSpec.describe Reports::Interactors::CalculateSalesByPeriod do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when an order is paid late at night in São Paulo time" do
      before do
        # 01:30 UTC on Feb 6th is 22:30 on Feb 5th in America/Sao_Paulo
        create(:order, shop: shop, total_price: 100.0, paid_at: Time.utc(2026, 2, 6, 1, 30), status: :delivered)
      end

      it "buckets the order on the local date" do
        service = described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
        breakdown = service.data[:current_period][:daily_breakdown]
        expect(breakdown.find { |d| d[:date] == "2026-02-05" }[:orders]).to eq(1)
        expect(breakdown.find { |d| d[:date] == "2026-02-06" }[:orders]).to eq(0)
      end
    end

    context "when shop has orders in the period" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-05", status: :delivered)
        create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-10", status: :delivered)
        create(:order, shop: shop, total_price: 150.0, paid_at: "2026-02-10", status: :delivered)
        # Previous period order
        create(:order, shop: shop, total_price: 80.0, paid_at: "2026-01-15", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns current period metrics" do
        data = service.data[:current_period]
        expect(data[:total_orders]).to eq(3)
        expect(data[:gross_revenue]).to eq(450.0)
        expect(data[:average_ticket]).to eq(150.0)
      end

      it "returns correct start and end dates" do
        data = service.data[:current_period]
        expect(data[:start_date]).to eq("2026-02-01")
        expect(data[:end_date]).to eq("2026-02-28")
      end

      it "returns daily breakdown for each day in range" do
        breakdown = service.data[:current_period][:daily_breakdown]
        expect(breakdown.length).to eq(28)
      end

      it "returns daily breakdown with correct data" do
        breakdown = service.data[:current_period][:daily_breakdown]
        feb_5 = breakdown.find { |d| d[:date] == "2026-02-05" }
        expect(feb_5[:orders]).to eq(1)
        expect(feb_5[:revenue]).to eq(100.0)
        expect(feb_5[:label]).to eq("05/02")
      end

      it "returns daily breakdown with multiple orders on same day" do
        breakdown = service.data[:current_period][:daily_breakdown]
        feb_10 = breakdown.find { |d| d[:date] == "2026-02-10" }
        expect(feb_10[:orders]).to eq(2)
        expect(feb_10[:revenue]).to eq(350.0)
      end

      it "returns zero for days without orders" do
        breakdown = service.data[:current_period][:daily_breakdown]
        feb_1 = breakdown.find { |d| d[:date] == "2026-02-01" }
        expect(feb_1[:orders]).to eq(0)
        expect(feb_1[:revenue]).to eq(0.0)
      end

      it "returns previous period metrics" do
        data = service.data[:previous_period]
        expect(data[:total_orders]).to eq(1)
        expect(data[:gross_revenue]).to eq(80.0)
        expect(data[:average_ticket]).to eq(80.0)
      end

      it "calculates correct previous period dates" do
        data = service.data[:previous_period]
        expect(data[:start_date]).to eq("2026-01-04")
        expect(data[:end_date]).to eq("2026-01-31")
      end

      it "calculates comparison variations" do
        comparison = service.data[:comparison]
        expect(comparison[:orders_variation]).to eq(200.0)
        expect(comparison[:revenue_variation]).to eq(462.5)
        expect(comparison[:ticket_variation]).to eq(87.5)
      end
    end

    context "when shop has no orders" do
      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns zero metrics for current period" do
        data = service.data[:current_period]
        expect(data[:total_orders]).to eq(0)
        expect(data[:gross_revenue]).to eq(0.0)
        expect(data[:average_ticket]).to eq(0.0)
      end

      it "returns daily breakdown with all zeros" do
        breakdown = service.data[:current_period][:daily_breakdown]
        expect(breakdown.all? { |d| d[:orders] == 0 && d[:revenue] == 0.0 }).to be true
      end

      it "returns nil variations when previous period has no data" do
        comparison = service.data[:comparison]
        expect(comparison[:orders_variation]).to be_nil
        expect(comparison[:revenue_variation]).to be_nil
        expect(comparison[:ticket_variation]).to be_nil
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

      it "excludes cancelled orders from metrics" do
        data = service.data[:current_period]
        expect(data[:total_orders]).to eq(1)
        expect(data[:gross_revenue]).to eq(100.0)
      end

      it "excludes cancelled orders from daily breakdown" do
        breakdown = service.data[:current_period][:daily_breakdown]
        feb_10 = breakdown.find { |d| d[:date] == "2026-02-10" }
        expect(feb_10[:orders]).to eq(1)
        expect(feb_10[:revenue]).to eq(100.0)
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

    context "when date format is invalid" do
      subject(:service) do
        described_class.call(shop: shop, start_date: "invalid", end_date: "2026-02-28")
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("data")
      end
    end

    context "with a short period (7 days)" do
      before do
        create(:order, shop: shop, total_price: 50.0, paid_at: "2026-02-22", status: :delivered)
        create(:order, shop: shop, total_price: 75.0, paid_at: "2026-02-25", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-22", end_date: "2026-02-28")
      end

      it "returns correct number of days in breakdown" do
        expect(service.data[:current_period][:daily_breakdown].length).to eq(7)
      end

      it "calculates previous period as 7 days before start" do
        previous = service.data[:previous_period]
        expect(previous[:start_date]).to eq("2026-02-15")
        expect(previous[:end_date]).to eq("2026-02-21")
      end
    end
  end
end
