require "rails_helper"

RSpec.describe Commissions::MonitorFraudJob, type: :job do
  let(:referrer) { create(:shop) }
  let(:referred) { create(:shop, referred_by_shop: referrer) }

  let(:last_month) { 1.month.ago }
  let(:year)  { last_month.year }
  let(:month) { last_month.month }

  def create_order(status)
    create(:order, shop: referred, status: status, created_at: last_month.beginning_of_month + 1.day)
  end

  describe "#perform" do
    context "when cancellation rate is above 10%" do
      let(:monthly_charge) { create(:monthly_charge, :paid, shop: referred) }
      let!(:commission) do
        create(:commission, monthly_charge: monthly_charge, referrer_shop: referrer, referred_shop: referred)
      end

      before do
        9.times { create_order(:delivered) }
        2.times { create_order(:cancelled) }
      end

      it "blocks commissions for the referred shop" do
        described_class.perform_now(year: year, month: month)
        expect(referred.reload.commissions_blocked).to be true
      end

      it "suspends pending commissions" do
        described_class.perform_now(year: year, month: month)
        expect(commission.reload).to be_suspended
      end
    end

    context "when cancellation rate is at or below 10%" do
      before do
        9.times { create_order(:delivered) }
        1.times { create_order(:cancelled) }
      end

      it "does not block the shop" do
        described_class.perform_now(year: year, month: month)
        expect(referred.reload.commissions_blocked).to be false
      end
    end

    context "when shop has no orders in the period" do
      it "does not block the shop" do
        described_class.perform_now(year: year, month: month)
        expect(referred.reload.commissions_blocked).to be false
      end
    end
  end
end
