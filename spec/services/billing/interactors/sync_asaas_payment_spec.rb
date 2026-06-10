require "rails_helper"

RSpec.describe Billing::Interactors::SyncAsaasPayment do
  let(:shop) { create(:shop) }
  let(:monthly_charge) do
    MonthlyCharge.create!(
      shop: shop,
      reference_year: 2026,
      reference_month: 3,
      monthly_revenue: 5000.0,
      billing_tier: :tier_79,
      charge_amount: 79.0,
      due_date: Date.new(2026, 4, 7),
      status: :pending,
      asaas_payment_id: "pay_abc123"
    )
  end

  subject(:service) { described_class.call(monthly_charge: monthly_charge) }

  describe "#call" do
    context "when charge has no asaas_payment_id" do
      before { monthly_charge.update!(asaas_payment_id: nil) }

      it "succeeds without calling Asaas" do
        expect_any_instance_of(Billing::AsaasClient).not_to receive(:get_payment)
        expect(service.success?).to be true
      end
    end

    context "when charge is already paid" do
      before { monthly_charge.update!(status: :paid, paid_at: Time.current) }

      it "succeeds without calling Asaas" do
        expect_any_instance_of(Billing::AsaasClient).not_to receive(:get_payment)
        expect(service.success?).to be true
      end
    end

    context "when charge is already cancelled" do
      before { monthly_charge.update!(status: :cancelled) }

      it "succeeds without calling Asaas" do
        expect_any_instance_of(Billing::AsaasClient).not_to receive(:get_payment)
        expect(service.success?).to be true
      end
    end

    context "when Asaas returns RECEIVED status" do
      before do
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_payment).and_return(
          { success: true, data: { status: "RECEIVED", paymentDate: "2026-04-01" } }
        )
      end

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "marks the charge as paid" do
        service
        expect(monthly_charge.reload.status).to eq("paid")
        expect(monthly_charge.paid_at).to be_present
      end
    end

    context "when Asaas returns CONFIRMED status" do
      before do
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_payment).and_return(
          { success: true, data: { status: "CONFIRMED", paymentDate: nil } }
        )
      end

      it "marks the charge as paid" do
        service
        expect(monthly_charge.reload.status).to eq("paid")
      end
    end

    context "when Asaas returns OVERDUE status" do
      before do
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_payment).and_return(
          { success: true, data: { status: "OVERDUE" } }
        )
      end

      it "marks the charge as overdue" do
        service
        expect(monthly_charge.reload.status).to eq("overdue")
      end
    end

    context "when Asaas returns REFUNDED status" do
      before do
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_payment).and_return(
          { success: true, data: { status: "REFUNDED" } }
        )
      end

      it "cancels the charge" do
        service
        expect(monthly_charge.reload.status).to eq("cancelled")
      end
    end

    context "when Asaas returns an error" do
      before do
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_payment).and_return(
          { success: false, error: "Payment not found" }
        )
      end

      it "succeeds (logs warning instead of failing)" do
        expect(service.success?).to be true
      end
    end

    context "when payment is received and shop is billing_delinquent" do
      before do
        shop.update!(billing_delinquent: true, delinquent_since: 3.days.ago)
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_payment).and_return(
          { success: true, data: { status: "RECEIVED", paymentDate: "2026-04-01" } }
        )
      end

      it "unblocks the shop" do
        service
        expect(shop.reload.billing_delinquent).to be false
      end
    end
  end
end
