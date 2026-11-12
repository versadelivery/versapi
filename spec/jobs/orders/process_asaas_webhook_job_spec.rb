require "rails_helper"

RSpec.describe Orders::ProcessAsaasWebhookJob, type: :job do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop, asaas_payment_id: "pay_order123", status: :received) }

  let(:payload) do
    { "payment" => { "id" => "pay_order123", "paymentDate" => "2026-04-01" } }
  end

  describe "#perform" do
    context "when asaas_payment_id is blank" do
      it "returns early without doing anything" do
        expect(Order).not_to receive(:find_by)
        described_class.new.perform(shop.id, "PAYMENT_CONFIRMED", "", payload)
      end
    end

    context "when event_type is not in expected list" do
      it "returns early" do
        expect(Order).not_to receive(:find_by)
        described_class.new.perform(shop.id, "UNKNOWN_EVENT", "pay_order123", payload)
      end
    end

    context "when order is not found" do
      it "logs a warning" do
        expect(Rails.logger).to receive(:warn).with(/Pedido não encontrado/)
        described_class.new.perform(shop.id, "PAYMENT_CONFIRMED", "pay_notexist", payload)
      end
    end

    context "PAYMENT_CONFIRMED event" do
      before { order }

      it "marks the order as paid" do
        described_class.new.perform(shop.id, "PAYMENT_CONFIRMED", "pay_order123", payload)
        expect(order.reload.paid_at).to be_present
      end

      it "does not re-set paid_at if already paid" do
        already_paid_at = 1.hour.ago
        order.update!(paid_at: already_paid_at)
        described_class.new.perform(shop.id, "PAYMENT_CONFIRMED", "pay_order123", payload)
        expect(order.reload.paid_at.to_i).to eq(already_paid_at.to_i)
      end

      it "logs success" do
        # Salvar o pedido enfileira o aviso do painel, e o ActiveJob também registra no logger
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/marcado como pago/)
        described_class.new.perform(shop.id, "PAYMENT_CONFIRMED", "pay_order123", payload)
      end
    end

    context "PAYMENT_RECEIVED event" do
      before { order }

      it "marks the order as paid" do
        described_class.new.perform(shop.id, "PAYMENT_RECEIVED", "pay_order123", payload)
        expect(order.reload.paid_at).to be_present
      end
    end

    context "PAYMENT_OVERDUE event" do
      before { order }

      it "cancels the order" do
        described_class.new.perform(shop.id, "PAYMENT_OVERDUE", "pay_order123", payload)
        expect(order.reload.status).to eq("cancelled")
      end

      it "sets a cancellation reason" do
        described_class.new.perform(shop.id, "PAYMENT_OVERDUE", "pay_order123", payload)
        expect(order.reload.cancellation_reason).to include("PAYMENT_OVERDUE")
      end
    end

    context "PAYMENT_DELETED event" do
      before { order }

      it "cancels the order" do
        described_class.new.perform(shop.id, "PAYMENT_DELETED", "pay_order123", payload)
        expect(order.reload.status).to eq("cancelled")
      end
    end
  end
end
