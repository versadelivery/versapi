require "rails_helper"

RSpec.describe Orders::Interactors::ApplyCoupon do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop, total_items_price: 100.0, total_price: 100.0) }

  describe "#call" do
    context "when no coupon_code is provided" do
      subject(:service) { described_class.call(order: order, params: {}) }

      it "succeeds without applying any coupon" do
        expect(service.success?).to be true
        expect(order.reload.coupon).to be_nil
      end
    end

    context "when coupon_code is blank" do
      subject(:service) { described_class.call(order: order, params: { coupon_code: "" }) }

      it "succeeds without applying any coupon" do
        expect(service.success?).to be true
        expect(order.reload.coupon).to be_nil
      end
    end

    context "when coupon does not exist" do
      subject(:service) { described_class.call(order: order, params: { coupon_code: "NONEXISTENT" }) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("não encontrado")
      end
    end

    context "when coupon is inactive" do
      let(:coupon) { create(:coupon, :inactive, shop: shop) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "fails with inactive error" do
        expect(service.success?).to be false
        expect(service.error).to include("inativo")
      end
    end

    context "when coupon is expired" do
      let(:coupon) { create(:coupon, :expired, shop: shop) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "fails with expired error" do
        expect(service.success?).to be false
        expect(service.error).to include("expirado")
      end
    end

    context "when coupon has not started yet" do
      let(:coupon) { create(:coupon, :not_started, shop: shop) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "fails with not started error" do
        expect(service.success?).to be false
        expect(service.error).to include("ainda não")
      end
    end

    context "when coupon is exhausted" do
      let(:coupon) { create(:coupon, :exhausted, shop: shop) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "fails with exhausted error" do
        expect(service.success?).to be false
        expect(service.error).to include("esgotado")
      end
    end

    context "when order total is below minimum order value" do
      let(:coupon) { create(:coupon, shop: shop, minimum_order_value: 200.0, value: 10.0) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "fails with minimum order error" do
        expect(service.success?).to be false
        expect(service.error).to include("Valor mínimo")
      end
    end

    context "when applying a fixed_value coupon" do
      let(:coupon) { create(:coupon, shop: shop, discount_type: :fixed_value, value: 15.0) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "applies fixed discount" do
        expect(service.success?).to be true
        expect(order.reload.discount_amount).to eq(15.0)
      end

      it "associates the coupon with the order" do
        service
        expect(order.reload.coupon).to eq(coupon)
      end

      it "increments coupon usage_count" do
        expect { service }.to change { coupon.reload.usage_count }.by(1)
      end
    end

    context "when fixed_value coupon value exceeds total_items_price" do
      let(:coupon) { create(:coupon, shop: shop, discount_type: :fixed_value, value: 200.0) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "caps discount at total_items_price" do
        service
        expect(order.reload.discount_amount).to eq(100.0)
      end
    end

    context "when applying a percentage coupon" do
      let(:coupon) { create(:coupon, :percentage, shop: shop, value: 10.0) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "calculates percentage discount" do
        service
        expect(order.reload.discount_amount).to eq(10.0) # 10% of 100
      end
    end

    context "when percentage discount has more than 2 decimals" do
      let(:order) { create(:order, shop: shop, total_items_price: 33.33, total_price: 33.33) }
      let(:coupon) { create(:coupon, :percentage, shop: shop, value: 10.0) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "rounds the discount to 2 decimals" do
        service
        expect(order.reload.discount_amount).to eq(3.33)
      end
    end

    context "when minimum_order_value is zero" do
      let(:coupon) { create(:coupon, shop: shop, minimum_order_value: 0, value: 5.0) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: coupon.code }) }

      it "succeeds without minimum check" do
        expect(service.success?).to be true
      end
    end

    context "when coupon code has lowercase/spaces" do
      let(:coupon) { create(:coupon, shop: shop, code: "SALE10", minimum_order_value: nil, value: 5.0) }

      subject(:service) { described_class.call(order: order, params: { coupon_code: "  sale10  " }) }

      it "finds the coupon case-insensitively and strips whitespace" do
        coupon # ensure created
        expect(service.success?).to be true
        expect(order.reload.coupon).to eq(coupon)
      end
    end
  end
end
