require "rails_helper"

RSpec.describe Reports::Interactors::CalculateCouponUsage do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has orders with coupons" do
      let(:coupon1) { create(:coupon, shop: shop, code: "PROMO10", discount_type: :fixed_value, value: 10.0) }
      let(:coupon2) { create(:coupon, shop: shop, code: "DESC20", discount_type: :percentage, value: 20.0) }

      before do
        create(:order, shop: shop, coupon: coupon1, discount_amount: 10.0,
               total_price: 90.0, paid_at: Time.current, status: :delivered)
        create(:order, shop: shop, coupon: coupon1, discount_amount: 10.0,
               total_price: 40.0, paid_at: Time.current, status: :delivered)
        create(:order, shop: shop, coupon: coupon2, discount_amount: 20.0,
               total_price: 80.0, paid_at: Time.current, status: :delivered)
        # Order without coupon (should be excluded)
        create(:order, shop: shop, coupon: nil, discount_amount: 0.0,
               total_price: 100.0, paid_at: Time.current, status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "groups by coupon" do
        expect(service.coupons.length).to eq(2)
      end

      it "orders by usage_count_period DESC" do
        expect(service.coupons.first[:code]).to eq("PROMO10")
        expect(service.coupons.first[:usage_count_period]).to eq(2)
      end

      it "includes discount type label" do
        promo = service.coupons.find { |c| c[:code] == "PROMO10" }
        expect(promo[:discount_type_label]).to eq("Valor Fixo")

        desc = service.coupons.find { |c| c[:code] == "DESC20" }
        expect(desc[:discount_type_label]).to eq("Percentual")
      end

      it "calculates total discount given per coupon" do
        promo = service.coupons.find { |c| c[:code] == "PROMO10" }
        expect(promo[:total_discount_given]).to eq(20.0)
      end

      it "calculates total orders revenue per coupon" do
        promo = service.coupons.find { |c| c[:code] == "PROMO10" }
        expect(promo[:total_orders_revenue]).to eq(130.0)
      end

      it "returns summary with total_coupons_used" do
        expect(service.summary[:total_coupons_used]).to eq(2)
      end

      it "returns summary with total_orders_with_coupon" do
        expect(service.summary[:total_orders_with_coupon]).to eq(3)
      end

      it "returns summary with total_discount_given" do
        expect(service.summary[:total_discount_given]).to eq(40.0)
      end

      it "returns summary with average_discount_per_order" do
        expect(service.summary[:average_discount_per_order]).to eq(13.33)
      end
    end

    context "when no orders with coupons" do
      before do
        create(:order, shop: shop, coupon: nil, discount_amount: 0.0,
               total_price: 100.0, paid_at: Time.current, status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns empty coupons" do
        expect(service.coupons).to be_empty
      end

      it "returns zero summary" do
        expect(service.summary[:total_coupons_used]).to eq(0)
        expect(service.summary[:total_orders_with_coupon]).to eq(0)
        expect(service.summary[:total_discount_given]).to eq(0.0)
        expect(service.summary[:average_discount_per_order]).to eq(0.0)
      end
    end

    context "when cancelled orders are excluded" do
      let(:coupon) { create(:coupon, shop: shop, code: "CANCEL") }

      before do
        create(:order, shop: shop, coupon: coupon, discount_amount: 10.0,
               total_price: 90.0, paid_at: Time.current, status: :cancelled)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "excludes cancelled orders" do
        expect(service.coupons).to be_empty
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
