require "rails_helper"

RSpec.describe Commissions::Interactors::GenerateForCharge do
  let(:referrer) { create(:shop, approved: true) }
  let(:referred) { create(:shop, referred_by_shop: referrer, referred_at: 1.month.ago) }
  let(:monthly_charge) do
    create(:monthly_charge, :paid, shop: referred, charge_amount: 59.0, paid_at: Time.current)
  end

  subject(:result) { described_class.call(monthly_charge: monthly_charge) }

  describe "#call" do
    context "when all conditions are met" do
      it "creates a commission" do
        expect { result }.to change(Commission, :count).by(1)
      end

      it "calculates 12% of charge_amount" do
        result
        commission = Commission.last
        expect(commission.amount).to eq(9.48)
        expect(commission.rate).to eq(12.0)
        expect(commission.base_amount).to eq(59.0)
      end

      it "sets available_at to 15 business days from paid_at" do
        result
        commission = Commission.last
        expect(commission.available_at).to be > Date.current + 13.days
        expect(commission.available_at).to be <= Date.current + 22.days
      end

      it "links to the correct shops" do
        result
        commission = Commission.last
        expect(commission.referrer_shop).to eq(referrer)
        expect(commission.referred_shop).to eq(referred)
      end

      it "is idempotent — does not create duplicate for same charge" do
        result
        expect { described_class.call(monthly_charge: monthly_charge) }.not_to change(Commission, :count)
      end
    end

    context "when charge is not paid" do
      let(:monthly_charge) { create(:monthly_charge, shop: referred, charge_amount: 59.0) }

      it "does not create commission" do
        expect { result }.not_to change(Commission, :count)
      end
    end

    context "when charge_amount is zero (free tier)" do
      let(:monthly_charge) { create(:monthly_charge, :free, shop: referred) }

      it "does not create commission" do
        expect { result }.not_to change(Commission, :count)
      end
    end

    context "when shop has no referrer" do
      let(:referred) { create(:shop) }

      it "does not create commission" do
        expect { result }.not_to change(Commission, :count)
      end
    end

    context "when shop has commissions_blocked" do
      let(:referred) { create(:shop, referred_by_shop: referrer, commissions_blocked: true) }

      it "does not create commission" do
        expect { result }.not_to change(Commission, :count)
      end
    end
  end
end
