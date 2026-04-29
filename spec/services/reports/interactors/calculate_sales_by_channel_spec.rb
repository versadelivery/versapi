require "rails_helper"

RSpec.describe Reports::Interactors::CalculateSalesByChannel do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has orders from different channels" do
      let(:table_session) { create(:table_session, shop: shop) }

      before do
        # Delivery orders
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10 12:00:00", status: :delivered, withdrawal: false, table_session: nil)
        create(:order, shop: shop, total_price: 150.0, paid_at: "2026-02-11 13:00:00", status: :delivered, withdrawal: false, table_session: nil)
        # Counter orders
        create(:order, shop: shop, total_price: 80.0, paid_at: "2026-02-10 14:00:00", status: :delivered, withdrawal: true)
        # Table orders
        create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-12 19:00:00", status: :delivered, table_session: table_session)
        create(:order, shop: shop, total_price: 120.0, paid_at: "2026-02-13 20:00:00", status: :delivered, table_session: table_session)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns 3 channels" do
        expect(service.data.length).to eq(3)
      end

      it "groups delivery orders correctly" do
        delivery = service.data.find { |d| d[:key] == "delivery" }
        expect(delivery[:orders]).to eq(2)
        expect(delivery[:revenue]).to eq(250.0)
        expect(delivery[:label]).to eq("Delivery")
      end

      it "groups counter orders correctly" do
        counter = service.data.find { |d| d[:key] == "counter" }
        expect(counter[:orders]).to eq(1)
        expect(counter[:revenue]).to eq(80.0)
        expect(counter[:label]).to eq("Balcão")
      end

      it "groups table orders correctly" do
        table = service.data.find { |d| d[:key] == "table" }
        expect(table[:orders]).to eq(2)
        expect(table[:revenue]).to eq(320.0)
        expect(table[:label]).to eq("Mesa")
      end

      it "calculates average ticket" do
        delivery = service.data.find { |d| d[:key] == "delivery" }
        expect(delivery[:average_ticket]).to eq(125.0)
      end

      it "calculates percentages" do
        total_pct = service.data.sum { |d| d[:order_percentage] }
        expect(total_pct).to be_within(0.5).of(100.0)
      end

      it "returns summary with top channel" do
        expect(service.summary[:total_orders]).to eq(5)
        expect(service.summary[:total_revenue]).to eq(650.0)
        expect(service.summary[:top_channel]).to be_present
        expect(service.summary[:top_channel][:label]).to eq("Mesa")
      end

      it "includes colors" do
        service.data.each do |channel|
          expect(channel[:color]).to be_present
        end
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

      it "returns all channels with zero" do
        expect(service.data.all? { |d| d[:orders] == 0 }).to be true
      end

      it "returns nil top channel" do
        expect(service.summary[:top_channel]).to be_nil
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
