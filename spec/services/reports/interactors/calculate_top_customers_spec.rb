require "rails_helper"

RSpec.describe Reports::Interactors::CalculateTopCustomers do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "with registered and manual customers" do
      let(:customer1) { create(:customer) }
      let(:customer2) { create(:customer) }

      before do
        create(:order, shop: shop, customer: customer1, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
        create(:order, shop: shop, customer: customer1, total_price: 150.0, paid_at: "2026-02-12", status: :delivered)
        create(:order, shop: shop, customer: customer2, total_price: 200.0, paid_at: "2026-02-15", status: :delivered)

        # Manual customer (PDV)
        create(:order, shop: shop, customer: nil, customer_name: "Carlos PDV", customer_phone: "11888880003",
               total_price: 80.0, paid_at: "2026-02-18", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "includes both registered and manual customers" do
        expect(service.customers.length).to eq(3)
      end

      it "sorts customers by total_spent DESC" do
        spent_values = service.customers.map { |c| c[:total_spent] }
        expect(spent_values).to eq(spent_values.sort.reverse)
      end

      it "calculates registered customer totals correctly" do
        c1 = service.customers.find { |c| c[:name] == customer1.name }
        expect(c1[:order_count]).to eq(2)
        expect(c1[:total_spent]).to eq(250.0)
      end

      it "includes manual customer data" do
        carlos = service.customers.find { |c| c[:name] == "Carlos PDV" }
        expect(carlos[:order_count]).to eq(1)
        expect(carlos[:total_spent]).to eq(80.0)
        expect(carlos[:phone]).to eq("11888880003")
      end

      it "returns correct summary" do
        expect(service.summary[:total_unique_customers]).to eq(3)
        expect(service.summary[:total_revenue]).to eq(530.0)
        expect(service.summary[:average_per_customer]).to eq(176.67)
      end
    end

    context "when cancelled orders are excluded" do
      let(:customer) { create(:customer) }

      before do
        create(:order, shop: shop, customer: customer, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
        create(:order, shop: shop, customer: customer, total_price: 500.0, paid_at: "2026-02-10", status: :cancelled)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "excludes cancelled orders" do
        expect(service.customers.first[:total_spent]).to eq(100.0)
      end
    end

    context "when shop has no orders" do
      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns empty customers" do
        expect(service.customers).to be_empty
      end

      it "returns zero summary" do
        expect(service.summary[:total_unique_customers]).to eq(0)
        expect(service.summary[:total_revenue]).to eq(0.0)
        expect(service.summary[:average_per_customer]).to eq(0.0)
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
