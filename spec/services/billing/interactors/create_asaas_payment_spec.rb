require "rails_helper"

RSpec.describe Billing::Interactors::CreateAsaasPayment do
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
      status: :pending
    )
  end
  let(:asaas_customer_id) { "cus_abc123" }

  subject(:service) do
    described_class.call(
      shop: shop,
      monthly_charge: monthly_charge,
      asaas_customer_id: asaas_customer_id
    )
  end

  describe "#call" do
    context "when charge amount is zero" do
      let(:monthly_charge) do
        MonthlyCharge.create!(
          shop: shop,
          reference_year: 2026,
          reference_month: 3,
          monthly_revenue: 0,
          billing_tier: :free,
          charge_amount: 0,
          due_date: Date.new(2026, 4, 7),
          status: :paid
        )
      end

      it "succeeds without calling Asaas" do
        expect_any_instance_of(Billing::AsaasClient).not_to receive(:create_payment)
        expect(service.success?).to be true
      end
    end

    context "when charge already has an asaas_payment_id" do
      before { monthly_charge.update!(asaas_payment_id: "pay_existing") }

      it "succeeds without creating a new payment" do
        expect_any_instance_of(Billing::AsaasClient).not_to receive(:create_payment)
        expect(service.success?).to be true
      end
    end

    context "when Asaas payment creation succeeds" do
      before do
        allow_any_instance_of(Billing::AsaasClient).to receive(:create_payment).and_return(
          { success: true, data: { id: "pay_new789", invoiceUrl: "https://asaas.com/invoice/123" } }
        )
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_pix_qr_code).and_return(
          { success: true, data: { payload: "00020126" } }
        )
      end

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "updates the monthly charge with payment data" do
        service
        monthly_charge.reload
        expect(monthly_charge.asaas_payment_id).to eq("pay_new789")
        expect(monthly_charge.asaas_invoice_url).to eq("https://asaas.com/invoice/123")
      end

      it "updates the monthly charge with pix code" do
        service
        monthly_charge.reload
        expect(monthly_charge.asaas_pix_code).to eq("00020126")
      end
    end

    context "when Asaas payment creation fails" do
      before do
        allow_any_instance_of(Billing::AsaasClient).to receive(:create_payment).and_return(
          { success: false, error: "Customer not found" }
        )
      end

      it "fails" do
        expect(service.failure?).to be true
      end

      it "sets the error message" do
        expect(service.error).to include("Customer not found")
      end
    end

    context "when pix qr code fetch fails gracefully" do
      before do
        allow_any_instance_of(Billing::AsaasClient).to receive(:create_payment).and_return(
          { success: true, data: { id: "pay_abc", invoiceUrl: nil } }
        )
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_pix_qr_code).and_return(
          { success: false, error: "Not found" }
        )
      end

      it "still succeeds" do
        expect(service.success?).to be true
      end
    end
  end
end
