require "rails_helper"

RSpec.describe Billing::Interactors::CreateMonthlyCharge do
  let(:shop) { create(:shop) }
  let(:base_context) do
    {
      shop: shop,
      reference_year: 2026,
      reference_month: 3,
      monthly_revenue: 5000.0,
      billing_tier: :tier_59,
      charge_amount: 59.0
    }
  end

  describe "#call" do
    subject(:service) { described_class.call(base_context) }

    context "when no existing charge" do
      it "succeeds" do
        expect(service.success?).to be true
      end

      it "creates a monthly charge" do
        expect { service }.to change(MonthlyCharge, :count).by(1)
      end

      it "sets the monthly charge on context" do
        expect(service.monthly_charge).to be_a(MonthlyCharge)
        expect(service.monthly_charge.reference_month).to eq(3)
        expect(service.monthly_charge.reference_year).to eq(2026)
        expect(service.monthly_charge.billing_tier).to eq("tier_59")
        expect(service.monthly_charge.charge_amount).to eq(59.0)
      end

      it "sets the due date to the 7th of the next month" do
        expect(service.monthly_charge.due_date).to eq(Date.new(2026, 4, 7))
      end

      it "sets status to pending for non-zero charge" do
        expect(service.monthly_charge.status).to eq("pending")
      end
    end

    context "when charge amount is zero (free tier)" do
      subject(:service) { described_class.call(base_context.merge(charge_amount: 0, billing_tier: :free)) }

      it "sets status to paid" do
        expect(service.monthly_charge.status).to eq("paid")
      end
    end

    context "when a pending charge already exists for the period" do
      before do
        MonthlyCharge.create!(
          shop: shop,
          reference_year: 2026,
          reference_month: 3,
          monthly_revenue: 5000.0,
          billing_tier: :tier_59,
          charge_amount: 59.0,
          due_date: Date.new(2026, 4, 7),
          status: :pending
        )
      end

      it "fails" do
        expect(service.failure?).to be true
      end

      it "sets an error message" do
        expect(service.error).to include("já existe")
      end

      it "does not create a new charge" do
        expect { service }.not_to change(MonthlyCharge, :count)
      end
    end

    context "when a cancelled charge already exists for the period" do
      let!(:cancelled_charge) do
        MonthlyCharge.create!(
          shop: shop,
          reference_year: 2026,
          reference_month: 3,
          monthly_revenue: 5000.0,
          billing_tier: :tier_59,
          charge_amount: 59.0,
          due_date: Date.new(2026, 4, 7),
          status: :cancelled
        )
      end

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "destroys the cancelled charge and creates a new one" do
        expect { service }.not_to change(MonthlyCharge, :count)
        expect(MonthlyCharge.find_by(id: cancelled_charge.id)).to be_nil
        expect(service.monthly_charge).to be_persisted
        expect(service.monthly_charge.status).to eq("pending")
      end
    end
  end
end
