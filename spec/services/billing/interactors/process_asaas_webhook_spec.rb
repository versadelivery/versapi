require "rails_helper"

RSpec.describe Billing::Interactors::ProcessAsaasWebhook do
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

  def build_webhook_log(event_type:, payment_id: "pay_abc123", extra_payload: {})
    AsaasWebhookLog.create!(
      event_type: event_type,
      asaas_payment_id: payment_id,
      payload: { "payment" => { "id" => payment_id, "paymentDate" => "2026-04-01" }.merge(extra_payload) },
      status: :received
    )
  end

  describe "#call" do
    context "when event type is not a payment event" do
      let(:webhook_log) do
        AsaasWebhookLog.create!(
          event_type: "CUSTOMER_CREATED",
          payload: { "customer" => { "id" => "cus_123" } },
          status: :received
        )
      end

      it "succeeds without processing" do
        result = described_class.call(webhook_log: webhook_log)
        expect(result.success?).to be true
      end
    end

    context "when payment is not found in DB" do
      let(:webhook_log) { build_webhook_log(event_type: "PAYMENT_CONFIRMED", payment_id: "pay_notexist") }

      it "fails with an error" do
        result = described_class.call(webhook_log: webhook_log)
        expect(result.failure?).to be true
        expect(result.error).to include("Cobrança não encontrada")
      end
    end

    context "PAYMENT_CONFIRMED event" do
      let(:webhook_log) { build_webhook_log(event_type: "PAYMENT_CONFIRMED") }

      before { monthly_charge }

      it "succeeds" do
        result = described_class.call(webhook_log: webhook_log)
        expect(result.success?).to be true
      end

      it "marks the charge as paid" do
        described_class.call(webhook_log: webhook_log)
        expect(monthly_charge.reload.status).to eq("paid")
      end
    end

    context "PAYMENT_RECEIVED event" do
      let(:webhook_log) { build_webhook_log(event_type: "PAYMENT_RECEIVED") }

      before { monthly_charge }

      it "marks the charge as paid" do
        described_class.call(webhook_log: webhook_log)
        expect(monthly_charge.reload.status).to eq("paid")
      end
    end

    context "PAYMENT_OVERDUE event" do
      let(:webhook_log) { build_webhook_log(event_type: "PAYMENT_OVERDUE") }

      before { monthly_charge }

      it "marks the charge as overdue" do
        described_class.call(webhook_log: webhook_log)
        expect(monthly_charge.reload.status).to eq("overdue")
      end
    end

    context "PAYMENT_DELETED event" do
      let(:webhook_log) { build_webhook_log(event_type: "PAYMENT_DELETED") }

      before { monthly_charge }

      it "cancels the charge" do
        described_class.call(webhook_log: webhook_log)
        expect(monthly_charge.reload.status).to eq("cancelled")
      end
    end

    context "PAYMENT_REFUNDED event" do
      let(:webhook_log) { build_webhook_log(event_type: "PAYMENT_REFUNDED") }

      before { monthly_charge }

      it "cancels the charge" do
        described_class.call(webhook_log: webhook_log)
        expect(monthly_charge.reload.status).to eq("cancelled")
      end
    end

    context "when shop is delinquent and payment is confirmed" do
      let(:webhook_log) { build_webhook_log(event_type: "PAYMENT_CONFIRMED") }

      before do
        shop.update!(billing_delinquent: true, delinquent_since: 3.days.ago)
        monthly_charge
      end

      it "unblocks the shop" do
        described_class.call(webhook_log: webhook_log)
        expect(shop.reload.billing_delinquent).to be false
      end
    end
  end
end
