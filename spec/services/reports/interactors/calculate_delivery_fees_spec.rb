require "rails_helper"

RSpec.describe Reports::Interactors::CalculateDeliveryFees do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has delivery orders" do
      before do
        create(:order, shop: shop, delivery_person: "João", delivery_fee: 8.0,
               total_price: 50.0, paid_at: Time.current, status: :delivered)
        create(:order, shop: shop, delivery_person: "João", delivery_fee: 10.0,
               total_price: 60.0, paid_at: Time.current, status: :delivered)
        create(:order, shop: shop, delivery_person: "Maria", delivery_fee: 12.0,
               total_price: 70.0, paid_at: Time.current, status: :delivered)
        # Order without delivery person (should be excluded)
        create(:order, shop: shop, delivery_person: nil, delivery_fee: 5.0,
               total_price: 40.0, paid_at: Time.current, status: :delivered)
        # Order with zero delivery fee (should be excluded)
        create(:order, shop: shop, delivery_person: "Carlos", delivery_fee: 0.0,
               total_price: 30.0, paid_at: Time.current, status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "groups by delivery person" do
        expect(service.data.length).to eq(2)
      end

      it "orders by total_fees DESC" do
        expect(service.data.first[:delivery_person]).to eq("João")
      end

      it "calculates order count per person" do
        joao = service.data.find { |d| d[:delivery_person] == "João" }
        expect(joao[:order_count]).to eq(2)
      end

      it "calculates total fees per person" do
        joao = service.data.find { |d| d[:delivery_person] == "João" }
        expect(joao[:total_fees]).to eq(18.0)
      end

      it "calculates average fee per person" do
        joao = service.data.find { |d| d[:delivery_person] == "João" }
        expect(joao[:average_fee]).to eq(9.0)
      end

      it "returns summary with total_deliveries" do
        expect(service.summary[:total_deliveries]).to eq(3)
      end

      it "returns summary with total_fees" do
        expect(service.summary[:total_fees]).to eq(30.0)
      end

      it "returns summary with average_fee" do
        expect(service.summary[:average_fee]).to eq(10.0)
      end

      it "returns summary with total_drivers" do
        expect(service.summary[:total_drivers]).to eq(2)
      end
    end

    context "when no delivery orders" do
      before do
        create(:order, shop: shop, delivery_person: nil, delivery_fee: 0.0,
               total_price: 100.0, paid_at: Time.current, status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns empty data" do
        expect(service.data).to be_empty
      end

      it "returns zero summary" do
        expect(service.summary[:total_deliveries]).to eq(0)
        expect(service.summary[:total_fees]).to eq(0.0)
        expect(service.summary[:average_fee]).to eq(0.0)
        expect(service.summary[:total_drivers]).to eq(0)
      end
    end

    context "when cancelled orders are excluded" do
      before do
        create(:order, shop: shop, delivery_person: "João", delivery_fee: 10.0,
               total_price: 50.0, paid_at: Time.current, status: :cancelled)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "excludes cancelled orders" do
        expect(service.data).to be_empty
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
