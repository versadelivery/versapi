require "rails_helper"

RSpec.describe Coupons::Interactors::Destroy do
  let(:shop) { create(:shop) }
  let!(:coupon) { create(:coupon, shop: shop) }

  describe "#call" do
    context "when coupon belongs to shop" do
      subject(:service) { described_class.call(shop: shop, coupon: coupon) }

      it "deletes the coupon" do
        expect(service.success?).to be true
        expect(Coupon.find_by(id: coupon.id)).to be_nil
      end
    end

    context "when coupon was used in orders" do
      before { create(:order, shop: shop, coupon: coupon) }

      subject(:service) { described_class.call(shop: shop, coupon: coupon) }

      it "fails with a friendly message and keeps the coupon" do
        expect(service.success?).to be false
        expect(service.error).to include("já foi usado em pedidos")
        expect(Coupon.find_by(id: coupon.id)).to be_present
      end
    end

    context "when coupon does not belong to shop" do
      let(:other_shop) { create(:shop) }
      let!(:coupon) { create(:coupon, shop: other_shop) }

      subject(:service) { described_class.call(shop: shop, coupon: coupon) }

      it "fails with error message" do
        expect(service.success?).to be false
      end
    end

    context "when coupon is not present" do
      subject(:service) { described_class.call(shop: shop, coupon: nil) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
