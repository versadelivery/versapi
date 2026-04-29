require "rails_helper"

RSpec.describe Reports::Interactors::CalculateAverageDeliveryTime do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has orders with delivery time data" do
      before do
        create(:order, shop: shop, status: :delivered,
               left_for_delivery_at: Time.current - 40.minutes, delivered_at: Time.current,
               created_at: Time.current)
        create(:order, shop: shop, status: :delivered,
               left_for_delivery_at: Time.current - 20.minutes, delivered_at: Time.current,
               created_at: Time.current)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: Date.current.to_s, end_date: Date.current.to_s)
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns daily breakdown" do
        expect(service.data.length).to eq(1)
        expect(service.data[0][:order_count]).to eq(2)
      end

      it "calculates average delivery time" do
        expect(service.data[0][:average_minutes]).to eq(30.0)
      end

      it "returns summary with total_orders" do
        expect(service.summary[:total_orders]).to eq(2)
      end

      it "returns summary with overall_average_minutes" do
        expect(service.summary[:overall_average_minutes]).to eq(30.0)
      end

      it "returns best_day and worst_day" do
        expect(service.summary[:best_day]).not_to be_nil
        expect(service.summary[:worst_day]).not_to be_nil
      end
    end

    context "when no orders have delivery time data" do
      before do
        create(:order, shop: shop, status: :received, created_at: Time.current)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: Date.current.to_s, end_date: Date.current.to_s)
      end

      it "returns zero average" do
        expect(service.data[0][:average_minutes]).to eq(0.0)
        expect(service.data[0][:order_count]).to eq(0)
      end

      it "returns zero summary" do
        expect(service.summary[:total_orders]).to eq(0)
        expect(service.summary[:overall_average_minutes]).to eq(0.0)
        expect(service.summary[:best_day]).to be_nil
        expect(service.summary[:worst_day]).to be_nil
      end
    end

    context "with multiple days" do
      before do
        create(:order, shop: shop, status: :delivered,
               left_for_delivery_at: 2.days.ago - 15.minutes, delivered_at: 2.days.ago,
               created_at: 2.days.ago)
        create(:order, shop: shop, status: :delivered,
               left_for_delivery_at: Time.current - 45.minutes, delivered_at: Time.current,
               created_at: Time.current)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 2.days.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns entries for all days" do
        expect(service.data.length).to eq(3)
      end

      it "best_day has lowest average" do
        expect(service.summary[:best_day][:average_minutes]).to eq(15.0)
      end

      it "worst_day has highest average" do
        expect(service.summary[:worst_day][:average_minutes]).to eq(45.0)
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
