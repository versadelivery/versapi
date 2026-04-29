require "rails_helper"

RSpec.describe Coupons::Interactors::Create do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when params are valid" do
      let(:params) do
        {
          code: "PROMO10",
          discount_type: "fixed_value",
          value: 10.0,
          minimum_order_value: 50.0,
          usage_limit: 100,
          starts_at: 1.day.from_now,
          expires_at: 30.days.from_now,
          active: true
        }
      end

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "creates a coupon" do
        expect(service.success?).to be true
        expect(service.coupon).to be_persisted
        expect(service.coupon.shop).to eq(shop)
        expect(service.coupon.code).to eq("PROMO10")
        expect(service.coupon.value).to eq(10.0)
      end
    end

    context "when params are invalid" do
      let(:params) { { code: "", value: -1 } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when shop is not present" do
      subject(:service) { described_class.call(shop: nil, params: { code: "TEST", value: 10 }) }

      it "fails with error message" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
