require "rails_helper"

RSpec.describe Commissions::Interactors::ReverseForCharge do
  let(:referrer) { create(:shop) }
  let(:referred) { create(:shop, referred_by_shop: referrer) }
  let(:monthly_charge) { create(:monthly_charge, :paid, shop: referred) }

  subject(:result) { described_class.call(monthly_charge: monthly_charge) }

  describe "#call" do
    context "when there is a reversible commission" do
      let!(:commission) { create(:commission, monthly_charge: monthly_charge, referrer_shop: referrer, referred_shop: referred) }

      it "reverses the commission" do
        result
        expect(commission.reload).to be_reversed
      end
    end

    context "when commission is already paid" do
      let!(:commission) do
        payout = create(:commission_payout, shop: referrer)
        create(:commission, :paid, monthly_charge: monthly_charge, referrer_shop: referrer, referred_shop: referred, commission_payout: payout)
      end

      it "does not reverse the commission" do
        result
        expect(commission.reload).to be_paid
      end
    end

    context "when there is no commission for the charge" do
      it "succeeds without error" do
        expect(result.success?).to be true
      end
    end
  end
end
