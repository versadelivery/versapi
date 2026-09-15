require "rails_helper"

RSpec.describe Commissions::ReleaseAvailableJob, type: :job do
  describe "#perform" do
    let(:referrer) { create(:shop) }
    let(:referred) { create(:shop, referred_by_shop: referrer) }
    let(:monthly_charge1) { create(:monthly_charge, :paid, shop: referred) }
    let(:monthly_charge2) { create(:monthly_charge, :paid, shop: referred, reference_month: Date.current.prev_month.month) }

    let!(:releasable) do
      create(:commission, available_at: 1.day.ago, monthly_charge: monthly_charge1,
             referrer_shop: referrer, referred_shop: referred)
    end
    let!(:not_yet) do
      create(:commission, available_at: 5.days.from_now, monthly_charge: monthly_charge2,
             referrer_shop: referrer, referred_shop: referred)
    end

    it "releases commissions past their available_at" do
      described_class.perform_now
      expect(releasable.reload).to be_available
    end

    it "does not release future commissions" do
      described_class.perform_now
      expect(not_yet.reload).to be_pending
    end
  end
end
