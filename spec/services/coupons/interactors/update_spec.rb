require "rails_helper"

RSpec.describe Coupons::Interactors::Update do
  let(:shop) { create(:shop) }
  let(:coupon) { create(:coupon, shop: shop) }

  describe "#call" do
    context "when coupon belongs to shop" do
      let(:params) { { code: "NEWCODE", value: 20.0 } }

      subject(:service) { described_class.call(shop: shop, coupon: coupon, params: params) }

      it "updates the coupon" do
        expect(service.success?).to be true
        expect(coupon.reload.code).to eq("NEWCODE")
        expect(coupon.reload.value).to eq(20.0)
      end
    end

    context "when coupon does not belong to shop" do
      let(:other_shop) { create(:shop) }
      let(:coupon) { create(:coupon, shop: other_shop) }
      let(:params) { { code: "HACK" } }

      subject(:service) { described_class.call(shop: shop, coupon: coupon, params: params) }

      it "fails with error message" do
        expect(service.success?).to be false
      end
    end

    context "when params are invalid" do
      let(:params) { { value: -1 } }

      subject(:service) { described_class.call(shop: shop, coupon: coupon, params: params) }

      it "fails with error message" do
        expect(service.success?).to be false
      end
    end
  end
end
