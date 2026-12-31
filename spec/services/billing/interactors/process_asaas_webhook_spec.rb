require "rails_helper"

RSpec.describe Billing::Interactors::ProcessAsaasWebhook do
  let(:shop) { create(:shop) }
  let(:monthly_charge) do
    MonthlyCharge.create!(
      shop: shop,
      reference_year: 2026,
      reference_month: 3,
      monthly_revenue: 5000.0,
      billing_tier: :tier_59,
      charge_amount: 59.0,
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

    context "commission generation on PAYMENT_CONFIRMED" do
      let(:referrer) { create(:shop, approved: true) }
      let(:shop) { create(:shop, referred_by_shop: referrer, referred_at: 1.month.ago) }
      let(:webhook_log) { build_webhook_log(event_type: "PAYMENT_CONFIRMED") }

      before { monthly_charge }

      it "generates a commission for the referrer" do
        expect {
          described_class.call(webhook_log: webhook_log)
        }.to change(Commission, :count).by(1)

        commission = Commission.last
        expect(commission.referrer_shop).to eq(referrer)
        expect(commission.referred_shop).to eq(shop)
        expect(commission.amount).to eq(7.08) # 12% de 59,00
      end
    end

    context "commission reversal on PAYMENT_REFUNDED" do
      let(:referrer) { create(:shop, approved: true) }
      let(:shop) { create(:shop, referred_by_shop: referrer, referred_at: 1.month.ago) }
      let(:webhook_log_confirm) { build_webhook_log(event_type: "PAYMENT_CONFIRMED") }
      let(:webhook_log_refund) { build_webhook_log(event_type: "PAYMENT_REFUNDED") }

      before do
        monthly_charge
        described_class.call(webhook_log: webhook_log_confirm)
      end

      it "reverses the commission" do
        described_class.call(webhook_log: webhook_log_refund)
        expect(Commission.last.reload).to be_reversed
      end
    end
  end
end
