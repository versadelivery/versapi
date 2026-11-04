require "rails_helper"

RSpec.describe Coupons::Interactors::Validate do
  let(:shop) { create(:shop, approved: true) }
  let(:coupon) { create(:coupon, shop: shop, code: "SAVE10", active: true) }

  describe "#call" do
    context "when code is blank" do
      subject(:service) { described_class.call(code: "", shop_id: shop.id) }

      it "fails with code required error" do
        expect(service.success?).to be false
        expect(service.error).to include("obrigatório")
      end
    end

    context "when shop_id is blank" do
      subject(:service) { described_class.call(code: "SAVE10", shop_id: nil) }

      it "fails with shop required error" do
        expect(service.success?).to be false
        expect(service.error).to include("obrigatória")
      end
    end

    context "when coupon does not exist" do
      subject(:service) { described_class.call(code: "NOTEXIST", shop_id: shop.id) }

      it "fails with not found error" do
        expect(service.success?).to be false
        expect(service.error).to include("não encontrado")
      end
    end

    context "when coupon is inactive" do
      let(:inactive_coupon) { create(:coupon, :inactive, shop: shop, code: "INACTIVE") }

      subject(:service) { described_class.call(code: inactive_coupon.code, shop_id: shop.id) }

      it "fails with inactive error" do
        expect(service.success?).to be false
        expect(service.error).to include("inativo")
      end
    end

    context "when coupon is expired" do
      let(:expired_coupon) { create(:coupon, :expired, shop: shop, code: "EXPIRED") }

      subject(:service) { described_class.call(code: expired_coupon.code, shop_id: shop.id) }

      it "fails with expired error" do
        expect(service.success?).to be false
        expect(service.error).to include("expirado")
      end
    end

    context "when coupon has not started yet" do
      let(:future_coupon) { create(:coupon, :not_started, shop: shop, code: "FUTURE") }

      subject(:service) { described_class.call(code: future_coupon.code, shop_id: shop.id) }

      it "fails with not started error" do
        expect(service.success?).to be false
        expect(service.error).to include("ainda não")
      end
    end

    context "when coupon is exhausted" do
      let(:exhausted_coupon) { create(:coupon, :exhausted, shop: shop, code: "EXHAUST") }

      subject(:service) { described_class.call(code: exhausted_coupon.code, shop_id: shop.id) }

      it "fails with exhausted error" do
        expect(service.success?).to be false
        expect(service.error).to include("esgotado")
      end
    end

    context "when coupon is valid" do
      subject(:service) { described_class.call(code: coupon.code, shop_id: shop.id) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "returns the coupon" do
        expect(service.coupon).to eq(coupon)
      end
    end

    context "when code is provided with lowercase" do
      let(:lowercase_coupon) { create(:coupon, shop: shop, code: "LOWER10", active: true) }

      subject(:service) { described_class.call(code: "lower10", shop_id: shop.id) }

      before { lowercase_coupon }

      it "finds coupon regardless of case" do
        expect(service.success?).to be true
        expect(service.coupon).to eq(lowercase_coupon)
      end
    end
  end
end
