require "rails_helper"

RSpec.describe Reports::Interactors::CalculateMonthlyRevenue do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has orders in multiple months" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: 2.months.ago, status: :delivered)
        create(:order, shop: shop, total_price: 150.0, paid_at: 1.month.ago, status: :delivered)
        create(:order, shop: shop, total_price: 200.0, paid_at: 1.month.ago, status: :delivered)
        create(:order, shop: shop, total_price: 80.0, paid_at: Time.current, status: :delivered)
      end

      subject(:service) { described_class.call(shop: shop, months: 3) }

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns data with correct number of months" do
        expect(service.data.length).to eq(3)
      end

      it "returns revenue for each month" do
        revenues = service.data.map { |d| d[:revenue] }
        expect(revenues[0]).to eq(100.0)
        expect(revenues[1]).to eq(350.0)
        expect(revenues[2]).to eq(80.0)
      end

      it "calculates variation percentage" do
        expect(service.data[0][:variation_percentage]).to be_nil
        expect(service.data[1][:variation_percentage]).to eq(250.0)
        expect(service.data[2][:variation_percentage]).to eq(-77.1)
      end

      it "returns labels in correct format" do
        service.data.each do |d|
          expect(d[:label]).to match(%r{\A\w{3}/\d{2}\z})
        end
      end

      it "returns summary with total revenue" do
        expect(service.summary[:total_revenue]).to eq(530.0)
      end

      it "returns summary with average monthly" do
        expect(service.summary[:average_monthly]).to eq(176.67)
      end

      it "returns summary with best month" do
        expect(service.summary[:best_month][:revenue]).to eq(350.0)
      end
    end

    context "when shop has no orders" do
      subject(:service) { described_class.call(shop: shop, months: 3) }

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns data with zero revenues" do
        expect(service.data.length).to eq(3)
        expect(service.data.all? { |d| d[:revenue] == 0.0 }).to be true
      end

      it "returns summary with zero totals" do
        expect(service.summary[:total_revenue]).to eq(0.0)
        expect(service.summary[:average_monthly]).to eq(0.0)
      end
    end

    context "when cancelled orders are excluded" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: Time.current, status: :delivered)
        create(:order, shop: shop, total_price: 500.0, paid_at: Time.current, status: :cancelled)
      end

      subject(:service) { described_class.call(shop: shop, months: 1) }

      it "excludes cancelled orders from revenue" do
        expect(service.data[0][:revenue]).to eq(100.0)
      end
    end

    context "when months param is nil (defaults to 12)" do
      subject(:service) { described_class.call(shop: shop, months: nil) }

      it "returns 12 months of data" do
        expect(service.data.length).to eq(12)
      end
    end

    context "when shop is nil" do
      subject(:service) { described_class.call(shop: nil, months: 3) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
