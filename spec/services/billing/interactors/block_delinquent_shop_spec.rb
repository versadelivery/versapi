require "rails_helper"

RSpec.describe Billing::Interactors::BlockDelinquentShop do
  let(:shop) { create(:shop, approved: true) }
  let(:monthly_charge) do
    MonthlyCharge.create!(
      shop: shop,
      reference_year: 2026,
      reference_month: 3,
      monthly_revenue: 5000.0,
      charge_amount: 59.0,
      billing_tier: :tier_59,
      due_date: Date.new(2026, 4, 10),
      status: :overdue
    )
  end

  describe "#call" do
    subject(:service) { described_class.call(shop: shop, monthly_charge: monthly_charge) }

    it "succeeds" do
      expect(service.success?).to be true
    end

    it "marks the shop as delinquent" do
      service
      shop.reload
      expect(shop.billing_delinquent).to be true
      expect(shop.delinquent_since).to be_present
    end

    it "logs the action" do
      expect(Rails.logger).to receive(:info).with(/inadimplente/)
      service
    end
  end
end
