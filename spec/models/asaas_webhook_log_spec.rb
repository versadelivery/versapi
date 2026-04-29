require "rails_helper"

RSpec.describe AsaasWebhookLog, type: :model do
  describe "validations" do
    it "requires event_type" do
      log = AsaasWebhookLog.new(payload: { "payment" => {} })
      expect(log).not_to be_valid
      expect(log.errors[:event_type]).to be_present
    end

    it "requires payload" do
      log = AsaasWebhookLog.new(event_type: "PAYMENT_CONFIRMED")
      expect(log).not_to be_valid
      expect(log.errors[:payload]).to be_present
    end

    it "is valid with event_type and payload" do
      log = AsaasWebhookLog.new(
        event_type: "PAYMENT_CONFIRMED",
        payload: { "payment" => { "id" => "pay_123" } }
      )
      expect(log).to be_valid
    end
  end

  describe "enum status" do
    it "defaults to received" do
      log = AsaasWebhookLog.create!(
        event_type: "PAYMENT_CONFIRMED",
        payload: { "payment" => { "id" => "pay_123" } }
      )
      expect(log.status).to eq("received")
    end

    it "can be processed" do
      log = AsaasWebhookLog.create!(
        event_type: "PAYMENT_CONFIRMED",
        payload: { "payment" => {} }
      )
      expect { log.mark_processed! }.to change { log.reload.status }.from("received").to("processed")
    end

    it "can be failed" do
      log = AsaasWebhookLog.create!(
        event_type: "PAYMENT_CONFIRMED",
        payload: { "payment" => {} }
      )
      expect { log.mark_failed!("some error") }.to change { log.reload.status }.from("received").to("failed")
    end
  end

  describe "#mark_processed!" do
    let(:log) do
      AsaasWebhookLog.create!(
        event_type: "PAYMENT_CONFIRMED",
        payload: { "payment" => {} }
      )
    end

    it "sets status to processed" do
      log.mark_processed!
      expect(log.reload.status).to eq("processed")
    end
  end

  describe "#mark_failed!" do
    let(:log) do
      AsaasWebhookLog.create!(
        event_type: "PAYMENT_CONFIRMED",
        payload: { "payment" => {} }
      )
    end

    it "sets status to failed" do
      log.mark_failed!("Something went wrong")
      expect(log.reload.status).to eq("failed")
    end

    it "sets the error_message" do
      log.mark_failed!("Something went wrong")
      expect(log.reload.error_message).to eq("Something went wrong")
    end
  end
end
