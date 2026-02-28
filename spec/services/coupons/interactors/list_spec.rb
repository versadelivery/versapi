require "rails_helper"

RSpec.describe Coupons::Interactors::List do
  let(:shop) { create(:shop) }

  describe "#call" do
    subject(:service) { described_class.call(shop: shop) }

    context "when shop has coupons" do
      let!(:coupon1) { create(:coupon, shop: shop, created_at: 1.day.ago) }
      let!(:coupon2) { create(:coupon, shop: shop, created_at: Time.current) }

      it "returns coupons ordered by created_at desc" do
        expect(service.success?).to be true
        expect(service.coupons).to eq([ coupon2, coupon1 ])
      end
    end

    context "when shop has no coupons" do
      it "returns empty collection" do
        expect(service.success?).to be true
        expect(service.coupons).to be_empty
      end
    end

    context "when another shop has coupons" do
      let(:other_shop) { create(:shop) }
      let!(:other_coupon) { create(:coupon, shop: other_shop) }

      it "does not return coupons from other shops" do
        expect(service.success?).to be true
        expect(service.coupons).not_to include(other_coupon)
      end
    end
  end
end
