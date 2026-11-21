require "rails_helper"

RSpec.describe Reports::Interactors::CalculatePaymentMethods do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has orders with different payment methods" do
      before do
        create(:order, shop: shop, total_price: 100.0, payment_method: :cash, paid_at: "2026-02-10", status: :delivered)
        create(:order, shop: shop, total_price: 200.0, payment_method: :credit, paid_at: "2026-02-12", status: :delivered)
        create(:order, shop: shop, total_price: 150.0, payment_method: :debit, paid_at: "2026-02-15", status: :delivered)
        create(:order, shop: shop, total_price: 50.0, payment_method: :manual_pix, paid_at: "2026-02-18", status: :delivered)
        create(:order, shop: shop, total_price: 100.0, payment_method: :cash, paid_at: "2026-02-20", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns data for each payment method" do
        expect(service.data.length).to eq(4)
      end

      it "includes correct labels" do
        labels = service.data.map { |d| d[:label] }
        expect(labels).to include("Dinheiro", "Crédito", "Débito", "PIX")
      end

      it "includes correct colors" do
        cash_entry = service.data.find { |d| d[:key] == "cash" }
        expect(cash_entry[:color]).to eq("#22c55e")
      end

      it "calculates order counts correctly" do
        cash_entry = service.data.find { |d| d[:key] == "cash" }
        expect(cash_entry[:order_count]).to eq(2)
        expect(cash_entry[:revenue]).to eq(200.0)
      end

      it "calculates percentages" do
        total_order_pct = service.data.sum { |d| d[:order_percentage] }
        expect(total_order_pct).to be_within(0.5).of(100.0)
      end

      it "sorts by revenue DESC" do
        revenues = service.data.map { |d| d[:revenue] }
        expect(revenues).to eq(revenues.sort.reverse)
      end

      it "returns correct summary" do
        expect(service.summary[:total_orders]).to eq(5)
        expect(service.summary[:total_revenue]).to eq(600.0)
      end
    end

    context "when cancelled orders are excluded" do
      before do
        create(:order, shop: shop, total_price: 100.0, payment_method: :cash, paid_at: "2026-02-10", status: :delivered)
        create(:order, shop: shop, total_price: 500.0, payment_method: :cash, paid_at: "2026-02-10", status: :cancelled)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "excludes cancelled orders" do
        expect(service.summary[:total_orders]).to eq(1)
        expect(service.summary[:total_revenue]).to eq(100.0)
      end
    end

    context "when shop has no orders" do
      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns empty data" do
        expect(service.data).to be_empty
      end

      it "returns zero summary" do
        expect(service.summary[:total_orders]).to eq(0)
        expect(service.summary[:total_revenue]).to eq(0.0)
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

    context "with a split payment order" do
      it "gives each method only the part it received" do
        create(:order, shop: shop, total_price: 100.0, payment_method: :cash, paid_at: "2026-02-10", status: :delivered)
        split = create(:order, shop: shop, total_price: 50.0, payment_method: :cash, paid_at: "2026-02-11", status: :delivered)
        split.order_payments.create!(payment_method: "cash", amount: 20)
        split.order_payments.create!(payment_method: "credit", amount: 30)

        result = described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
        by = result.data.index_by { |d| d[:key] }

        expect(by["cash"]).to include(order_count: 2, revenue: 120.0)
        expect(by["credit"]).to include(order_count: 1, revenue: 30.0)
        expect(result.summary).to include(total_orders: 2, total_revenue: 150.0)
      end
    end
  end
end
