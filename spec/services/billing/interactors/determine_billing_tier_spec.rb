require "rails_helper"

RSpec.describe Billing::Interactors::DetermineBillingTier do
  describe "#call" do
    context "with revenue in the free tier (0-799.99)" do
      subject(:service) { described_class.call(monthly_revenue: 500.0) }

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "returns the free tier" do
        expect(service.billing_tier).to eq(:free)
        expect(service.charge_amount).to eq(0)
      end
    end

    context "with revenue in tier_39 (800-2999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 1500.0) }

      it "returns tier_39" do
        expect(service.billing_tier).to eq(:tier_39)
        expect(service.charge_amount).to eq(39)
      end
    end

    context "with revenue in tier_79 (3000-7999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 5000.0) }

      it "returns tier_79" do
        expect(service.billing_tier).to eq(:tier_79)
        expect(service.charge_amount).to eq(79)
      end
    end

    context "with revenue in tier_129 (8000-19999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 15000.0) }

      it "returns tier_129" do
        expect(service.billing_tier).to eq(:tier_129)
        expect(service.charge_amount).to eq(129)
      end
    end

    context "with revenue in tier_199 (20000-49999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 30000.0) }

      it "returns tier_199" do
        expect(service.billing_tier).to eq(:tier_199)
        expect(service.charge_amount).to eq(199)
      end
    end

    context "with revenue in tier_279 (50000-119999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 80000.0) }

      it "returns tier_279" do
        expect(service.billing_tier).to eq(:tier_279)
        expect(service.charge_amount).to eq(279)
      end
    end

    context "with revenue in tier_349 (120000+)" do
      subject(:service) { described_class.call(monthly_revenue: 150000.0) }

      it "returns tier_349" do
        expect(service.billing_tier).to eq(:tier_349)
        expect(service.charge_amount).to eq(349)
      end
    end

    context "with zero revenue" do
      subject(:service) { described_class.call(monthly_revenue: 0) }

      it "returns free tier" do
        expect(service.billing_tier).to eq(:free)
        expect(service.charge_amount).to eq(0)
      end
    end

    context "at the boundary of tier_39 (exactly 800)" do
      subject(:service) { described_class.call(monthly_revenue: 800.0) }

      it "returns tier_39" do
        expect(service.billing_tier).to eq(:tier_39)
        expect(service.charge_amount).to eq(39)
      end
    end
  end
end
