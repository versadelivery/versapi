require "rails_helper"

RSpec.describe Billing::CheckOverduePaymentsJob, type: :job do
  let(:shop) { create(:shop) }

  def create_charge(attrs = {})
    MonthlyCharge.create!({
      shop: shop,
      reference_year: 2026,
      reference_month: 3,
      monthly_revenue: 5000.0,
      billing_tier: :tier_59,
      charge_amount: 59.0,
      due_date: Date.new(2026, 4, 7),
      status: :pending
    }.merge(attrs))
  end

  describe "#perform" do
    context "marking overdue charges" do
      it "marks pending charges with past due_date as overdue" do
        charge = create_charge(due_date: 2.days.ago)
        described_class.new.perform
        expect(charge.reload.status).to eq("overdue")
      end

      it "does not mark charges with future due_date" do
        charge = create_charge(due_date: 2.days.from_now)
        described_class.new.perform
        expect(charge.reload.status).to eq("pending")
      end

      it "logs the count of overdue-marked charges" do
        create_charge(due_date: 2.days.ago)
        expect(Rails.logger).to receive(:info).with(/cobranças marcadas como overdue/)
        expect(Rails.logger).to receive(:info).with(/lojas bloqueadas/)
        described_class.new.perform
      end
    end

    context "blocking delinquent shops" do
      it "blocks shops with charges overdue for more than 3 days" do
        charge = create_charge(status: :overdue, due_date: 5.days.ago)
        described_class.new.perform
        expect(shop.reload.billing_delinquent).to be true
      end

      it "does not block shops with overdue charge less than 3 days old" do
        create_charge(status: :overdue, due_date: 1.day.ago)
        described_class.new.perform
        expect(shop.reload.billing_delinquent).to be false
      end

      it "does not re-block shops already marked delinquent" do
        shop.update!(billing_delinquent: true, delinquent_since: Time.current)
        create_charge(status: :overdue, due_date: 5.days.ago)
        expect(Billing::Interactors::BlockDelinquentShop).not_to receive(:call)
        described_class.new.perform
      end
    end
  end
end
