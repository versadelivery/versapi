require "rails_helper"

RSpec.describe Billing::Interactors::UnblockShop do
  let(:shop) { create(:shop, approved: true, billing_delinquent: true, delinquent_since: 3.days.ago) }

  describe "#call" do
    subject(:service) { described_class.call(shop: shop) }

    it "succeeds" do
      expect(service.success?).to be true
    end

    it "clears the delinquency status" do
      service
      shop.reload
      expect(shop.billing_delinquent).to be false
      expect(shop.delinquent_since).to be_nil
    end

    it "logs the action" do
      expect(Rails.logger).to receive(:info).with(/Inadimplencia/)
      service
    end
  end
end
