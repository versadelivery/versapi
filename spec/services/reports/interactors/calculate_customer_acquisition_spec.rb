require "rails_helper"

RSpec.describe Reports::Interactors::CalculateCustomerAcquisition do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "with new and returning customers" do
      let(:new_customer) { create(:customer) }
      let(:returning_customer) { create(:customer) }

      before do
        # Returning customer: first order was before the period
        create(:order, shop: shop, customer: returning_customer, total_price: 50.0, paid_at: "2026-01-15", status: :delivered)
        create(:order, shop: shop, customer: returning_customer, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)

        # New customer: first order is in the period
        create(:order, shop: shop, customer: new_customer, total_price: 200.0, paid_at: "2026-02-15", status: :delivered)
        create(:order, shop: shop, customer: new_customer, total_price: 150.0, paid_at: "2026-02-20", status: :delivered)

        # New manual customer
        create(:order, shop: shop, customer: nil, customer_name: "Carlos PDV", customer_phone: "11888880099",
               total_price: 80.0, paid_at: "2026-02-18", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "identifies new customers" do
        expect(service.summary[:new_customers]).to eq(2)
      end

      it "identifies returning customers" do
        expect(service.summary[:returning_customers]).to eq(1)
      end

      it "calculates new customer revenue" do
        expect(service.summary[:new_customers_revenue]).to eq(280.0)
      end

      it "calculates new customer percentage" do
        # 2 new out of 3 total unique customers
        expect(service.summary[:new_customer_percentage]).to eq(66.7)
      end

      it "calculates average first order value" do
        # 280 / 2 = 140
        expect(service.summary[:average_first_order]).to eq(140.0)
      end

      it "returns daily breakdown" do
        expect(service.breakdown.length).to eq(28)
      end

      it "marks days with new customer acquisitions" do
        feb_15 = service.breakdown.find { |d| d[:date] == "2026-02-15" }
        expect(feb_15[:new_customers]).to eq(1)
      end

      it "shows zero for days without new customers" do
        feb_1 = service.breakdown.find { |d| d[:date] == "2026-02-01" }
        expect(feb_1[:new_customers]).to eq(0)
      end
    end

    context "when cancelled orders are excluded" do
      let(:customer) { create(:customer) }

      before do
        create(:order, shop: shop, customer: customer, total_price: 100.0, paid_at: "2026-02-10", status: :cancelled)
        create(:order, shop: shop, customer: customer, total_price: 200.0, paid_at: "2026-02-15", status: :delivered)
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

      it "returns zero summary" do
        expect(service.summary[:new_customers]).to eq(0)
        expect(service.summary[:returning_customers]).to eq(0)
        expect(service.summary[:total_orders]).to eq(0)
      end

      it "returns empty breakdown" do
        expect(service.breakdown.all? { |d| d[:new_customers] == 0 }).to be true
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
