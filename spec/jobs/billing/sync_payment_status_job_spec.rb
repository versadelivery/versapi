require "rails_helper"

RSpec.describe Billing::SyncPaymentStatusJob, type: :job do
  let(:shop) { create(:shop) }

  def create_charge(attrs = {})
    MonthlyCharge.create!({
      shop: shop,
      reference_year: 2026,
      reference_month: 3,
      monthly_revenue: 5000.0,
      billing_tier: :tier_79,
      charge_amount: 79.0,
      due_date: Date.new(2026, 4, 7),
      status: :pending,
      asaas_payment_id: "pay_abc"
    }.merge(attrs))
  end

  describe "#perform" do
    context "when there are unpaid charges with asaas_payment_id" do
      before do
        create_charge
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_payment).and_return(
          { success: true, data: { status: "PENDING" } }
        )
      end

      it "calls SyncAsaasPayment for each charge" do
        expect(Billing::Interactors::SyncAsaasPayment).to receive(:call).once.and_call_original
        described_class.new.perform
      end

      it "logs the count of synced payments" do
        expect(Rails.logger).to receive(:info).with(/1 pagamentos sincronizados/)
        described_class.new.perform
      end
    end

    context "when there are no charges to sync" do
      it "logs zero synced payments" do
        expect(Rails.logger).to receive(:info).with(/0 pagamentos sincronizados/)
        described_class.new.perform
      end
    end

    context "when charge has no asaas_payment_id" do
      before { create_charge(asaas_payment_id: nil) }

      it "skips that charge" do
        expect(Billing::Interactors::SyncAsaasPayment).not_to receive(:call)
        described_class.new.perform
      end
    end

    context "when charge is already paid" do
      before { create_charge(status: :paid, paid_at: Time.current) }

      it "skips that charge" do
        expect(Billing::Interactors::SyncAsaasPayment).not_to receive(:call)
        described_class.new.perform
      end
    end
  end
end
