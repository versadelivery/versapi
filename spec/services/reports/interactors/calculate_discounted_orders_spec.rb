require "rails_helper"

RSpec.describe Reports::Interactors::CalculateDiscountedOrders do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has discounted orders" do
      let(:coupon) { create(:coupon, shop: shop, code: "PROMO20") }

      before do
        create(:order, shop: shop, total_items_price: 100.0, discount_amount: 20.0,
               total_price: 80.0, paid_at: Time.current, status: :delivered, coupon: coupon)
        create(:order, shop: shop, total_items_price: 50.0, discount_amount: 5.0,
               total_price: 45.0, paid_at: Time.current, status: :delivered)
        create(:order, shop: shop, total_items_price: 80.0, discount_amount: 0.0,
               total_price: 80.0, paid_at: Time.current, status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns only discounted orders" do
        expect(service.orders.length).to eq(2)
      end

      it "orders by discount_amount DESC" do
        expect(service.orders[0][:discount_amount]).to eq(20.0)
        expect(service.orders[1][:discount_amount]).to eq(5.0)
      end

      it "includes coupon code when present" do
        expect(service.orders[0][:coupon_code]).to eq("PROMO20")
        expect(service.orders[1][:coupon_code]).to be_nil
      end

      it "returns summary with total_discounted_orders" do
        expect(service.summary[:total_discounted_orders]).to eq(2)
      end

      it "returns summary with total_discount" do
        expect(service.summary[:total_discount]).to eq(25.0)
      end

      it "returns summary with average_discount" do
        expect(service.summary[:average_discount]).to eq(12.5)
      end

      it "returns summary with discount_percentage" do
        expect(service.summary[:discount_percentage]).to eq(66.7)
      end
    end

    context "when no discounted orders" do
      before do
        create(:order, shop: shop, discount_amount: 0.0, total_price: 100.0,
               paid_at: Time.current, status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns empty orders" do
        expect(service.orders).to be_empty
      end

      it "returns zero summary" do
        expect(service.summary[:total_discounted_orders]).to eq(0)
        expect(service.summary[:total_discount]).to eq(0.0)
        expect(service.summary[:average_discount]).to eq(0.0)
        expect(service.summary[:discount_percentage]).to eq(0.0)
      end
    end

    context "when cancelled orders are excluded" do
      before do
        create(:order, shop: shop, discount_amount: 10.0, total_price: 90.0,
               paid_at: Time.current, status: :cancelled)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "excludes cancelled orders" do
        expect(service.orders).to be_empty
      end
    end

    context "with non-legacy payment methods" do
      before do
        create(:order, shop: shop, total_items_price: 50.0, discount_amount: 5.0, total_price: 45.0,
               paid_at: Time.current, status: :delivered, payment_method: :food_voucher)
      end

      it "translates the payment method label" do
        service = described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
        expect(service.orders.first[:payment_method_label]).to eq("Vale alimentação / refeição")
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
