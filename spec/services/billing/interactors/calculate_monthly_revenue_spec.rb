require "rails_helper"

RSpec.describe Billing::Interactors::CalculateMonthlyRevenue do
  let(:shop) { create(:shop, approved: true) }

  describe "#call" do
    context "when there are paid orders in the reference period" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: Time.zone.local(2026, 3, 15), status: :delivered)
        create(:order, shop: shop, total_price: 200.0, paid_at: Time.zone.local(2026, 3, 20), status: :delivered)
      end

      subject(:service) { described_class.call(shop: shop, reference_year: 2026, reference_month: 3) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "calculates the total revenue for the period" do
        expect(service.monthly_revenue).to eq(300.0)
      end
    end

    context "when there are cancelled orders (should be excluded)" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: Time.zone.local(2026, 3, 15), status: :delivered)
        create(:order, shop: shop, total_price: 50.0, paid_at: Time.zone.local(2026, 3, 10), status: :cancelled)
      end

      subject(:service) { described_class.call(shop: shop, reference_year: 2026, reference_month: 3) }

      it "excludes cancelled orders" do
        expect(service.monthly_revenue).to eq(100.0)
      end
    end

    context "when there are no paid orders in the period" do
      subject(:service) { described_class.call(shop: shop, reference_year: 2026, reference_month: 3) }

      it "returns zero" do
        expect(service.monthly_revenue).to eq(0)
      end
    end

    context "when there are orders from different months" do
      before do
        # March order - should be included
        create(:order, shop: shop, total_price: 100.0, paid_at: Time.zone.local(2026, 3, 15), status: :delivered)
        # February order - should NOT be included
        create(:order, shop: shop, total_price: 200.0, paid_at: Time.zone.local(2026, 2, 15), status: :delivered)
      end

      subject(:service) { described_class.call(shop: shop, reference_year: 2026, reference_month: 3) }

      it "only includes orders from the reference month" do
        expect(service.monthly_revenue).to eq(100.0)
      end
    end

    context "when there are orders from different shops" do
      let(:other_shop) { create(:shop, approved: true) }

      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: Time.zone.local(2026, 3, 15), status: :delivered)
        create(:order, shop: other_shop, total_price: 999.0, paid_at: Time.zone.local(2026, 3, 15), status: :delivered)
      end

      subject(:service) { described_class.call(shop: shop, reference_year: 2026, reference_month: 3) }

      it "only includes orders from the given shop" do
        expect(service.monthly_revenue).to eq(100.0)
      end
    end
  end
end
