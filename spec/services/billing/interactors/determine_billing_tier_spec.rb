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

    context "with revenue in tier_29 (800-2999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 1500.0) }

      it "returns tier_29" do
        expect(service.billing_tier).to eq(:tier_29)
        expect(service.charge_amount).to eq(39)
      end
    end

    context "with revenue in tier_59 (3000-7999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 5000.0) }

      it "returns tier_59" do
        expect(service.billing_tier).to eq(:tier_59)
        expect(service.charge_amount).to eq(69)
      end
    end

    context "with revenue in tier_99 (8000-19999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 15000.0) }

      it "returns tier_99" do
        expect(service.billing_tier).to eq(:tier_99)
        expect(service.charge_amount).to eq(129)
      end
    end

    context "with revenue in tier_149 (20000-49999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 30000.0) }

      it "returns tier_149" do
        expect(service.billing_tier).to eq(:tier_149)
        expect(service.charge_amount).to eq(179)
      end
    end

    context "with revenue in tier_219 (50000-119999.99)" do
      subject(:service) { described_class.call(monthly_revenue: 80000.0) }

      it "returns tier_219" do
        expect(service.billing_tier).to eq(:tier_219)
        expect(service.charge_amount).to eq(229)
      end
    end

    context "with revenue in tier_299 (120000+)" do
      subject(:service) { described_class.call(monthly_revenue: 150000.0) }

      it "returns tier_299" do
        expect(service.billing_tier).to eq(:tier_299)
        expect(service.charge_amount).to eq(299)
      end
    end

    context "with zero revenue" do
      subject(:service) { described_class.call(monthly_revenue: 0) }

      it "returns free tier" do
        expect(service.billing_tier).to eq(:free)
        expect(service.charge_amount).to eq(0)
      end
    end

    context "at the boundary of tier_29 (exactly 800)" do
      subject(:service) { described_class.call(monthly_revenue: 800.0) }

      it "returns tier_29" do
        expect(service.billing_tier).to eq(:tier_29)
        expect(service.charge_amount).to eq(39)
      end
    end
  end
end
