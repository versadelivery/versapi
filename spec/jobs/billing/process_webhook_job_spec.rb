require "rails_helper"

RSpec.describe Billing::ProcessWebhookJob, type: :job do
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

  let(:webhook_log) do
    AsaasWebhookLog.create!(
      event_type: "PAYMENT_CONFIRMED",
      asaas_payment_id: "pay_abc123",
      payload: { "payment" => { "id" => "pay_abc123", "paymentDate" => "2026-04-01" } },
      status: :received
    )
  end

  describe "#perform" do
    context "when processing succeeds" do
      before { monthly_charge }

      it "marks the webhook log as processed" do
        described_class.new.perform(webhook_log.id)
        expect(webhook_log.reload.status).to eq("processed")
      end

      it "logs success" do
        expect(Rails.logger).to receive(:info).with(/processado com sucesso/)
        described_class.new.perform(webhook_log.id)
      end
    end

    context "when processing fails" do
      it "marks the webhook log as failed" do
        described_class.new.perform(webhook_log.id)
        expect(webhook_log.reload.status).to eq("failed")
      end

      it "logs the error" do
        expect(Rails.logger).to receive(:error).with(/Erro ao processar webhook/)
        described_class.new.perform(webhook_log.id)
      end
    end

    context "when webhook log does not exist" do
      it "raises ActiveRecord::RecordNotFound" do
        expect { described_class.new.perform(999999) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end
end
