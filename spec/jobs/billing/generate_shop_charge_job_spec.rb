require "rails_helper"

RSpec.describe Billing::GenerateShopChargeJob, type: :job do
  let(:shop) { create(:shop, cellphone: "(11) 99999-9999") }

  before do
    ShopBillingConfig.create!(
      shop: shop,
      document: "12.345.678/0001-95",
      billing_email: "billing@shop.com",
      asaas_customer_id: "cus_existing"
    )
  end

  describe "#perform" do
    context "when the organizer succeeds" do
      it "logs success" do
        expect(Rails.logger).to receive(:info).with(/Cobrança gerada/)
        described_class.new.perform(shop.id, 2026, 3)
      end

      it "creates a monthly charge" do
        expect { described_class.new.perform(shop.id, 2026, 3) }.to change(MonthlyCharge, :count).by(1)
      end
    end

    context "when the shop does not exist" do
      it "raises ActiveRecord::RecordNotFound" do
        expect { described_class.new.perform(999999, 2026, 3) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    context "when the organizer fails" do
      before do
        MonthlyCharge.create!(
          shop: shop,
          reference_year: 2026,
          reference_month: 3,
          monthly_revenue: 0,
          billing_tier: :free,
          charge_amount: 0,
          due_date: Date.new(2026, 4, 7),
          status: :pending
        )
      end

      it "logs the error" do
        expect(Rails.logger).to receive(:error).with(/Erro ao gerar cobrança/)
        described_class.new.perform(shop.id, 2026, 3)
      end
    end
  end
end
