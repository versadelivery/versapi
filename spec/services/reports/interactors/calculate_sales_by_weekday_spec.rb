require "rails_helper"

RSpec.describe Reports::Interactors::CalculateSalesByWeekday do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has orders on different days" do
      before do
        # 2026-02-09 is Monday, 2026-02-10 is Tuesday, 2026-02-14 is Saturday
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-09 12:00:00", status: :delivered)
        create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-09 18:00:00", status: :delivered)
        create(:order, shop: shop, total_price: 150.0, paid_at: "2026-02-10 12:00:00", status: :delivered)
        create(:order, shop: shop, total_price: 80.0, paid_at: "2026-02-14 20:00:00", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns data for all 7 weekdays" do
        expect(service.data.length).to eq(7)
      end

      it "includes correct labels" do
        labels = service.data.map { |d| d[:label] }
        expect(labels).to eq(%w[Domingo Segunda Terça Quarta Quinta Sexta Sábado])
      end

      it "includes short labels" do
        short = service.data.map { |d| d[:short_label] }
        expect(short).to eq(%w[Dom Seg Ter Qua Qui Sex Sáb])
      end

      it "calculates average ticket per day" do
        monday = service.data.find { |d| d[:label] == "Segunda" }
        expect(monday[:average_ticket]).to eq(150.0)
      end

      it "returns summary with best day" do
        expect(service.summary[:total_orders]).to eq(4)
        expect(service.summary[:best_day]).to be_present
        expect(service.summary[:best_day][:label]).to eq("Segunda")
      end
    end

    context "when cancelled orders are excluded" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10 12:00:00", status: :delivered)
        create(:order, shop: shop, total_price: 500.0, paid_at: "2026-02-10 12:00:00", status: :cancelled)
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

      it "returns all days with zero" do
        expect(service.data.all? { |d| d[:orders] == 0 }).to be true
      end

      it "returns nil best day" do
        expect(service.summary[:best_day]).to be_nil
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
