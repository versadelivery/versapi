require "rails_helper"

RSpec.describe Billing::Organizers::GenerateCharge do
  let(:shop) { create(:shop, cellphone: "(11) 99999-9999") }

  before do
    ShopBillingConfig.create!(
      shop: shop,
      document: "12.345.678/0001-95",
      billing_email: "billing@shop.com",
      asaas_customer_id: "cus_existing"
    )
  end

  describe "#call" do
    subject(:result) do
      described_class.call(
        shop: shop,
        reference_year: 2026,
        reference_month: 3
      )
    end

    context "when the full flow succeeds (free tier, no Asaas payment needed)" do
      it "succeeds" do
        expect(result.success?).to be true
      end

      it "creates a monthly charge" do
        expect { result }.to change(MonthlyCharge, :count).by(1)
      end

      it "sets billing_tier to free (no orders)" do
        expect(result.monthly_charge.billing_tier).to eq("free")
        expect(result.monthly_charge.charge_amount).to eq(0)
        expect(result.monthly_charge.status).to eq("paid")
      end
    end

    context "when shop has revenue requiring payment" do
      before do
        create(:order, shop: shop, total_price: 5000.0, paid_at: Time.zone.local(2026, 3, 15), status: :delivered)

        allow_any_instance_of(Billing::AsaasClient).to receive(:create_payment).and_return(
          { success: true, data: { id: "pay_new", invoiceUrl: "https://asaas.com/invoice/abc" } }
        )
        allow_any_instance_of(Billing::AsaasClient).to receive(:get_pix_qr_code).and_return(
          { success: true, data: { payload: "00020126" } }
        )
      end

      it "succeeds" do
        expect(result.success?).to be true
      end

      it "creates a monthly charge in pending status" do
        expect(result.monthly_charge.status).to eq("pending")
        expect(result.monthly_charge.billing_tier).to eq("tier_59")
      end

      it "sets the asaas_payment_id on the charge" do
        expect(result.monthly_charge.reload.asaas_payment_id).to eq("pay_new")
      end
    end

    context "when a charge already exists" do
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

      it "fails" do
        expect(result.failure?).to be true
      end
    end
  end
end
