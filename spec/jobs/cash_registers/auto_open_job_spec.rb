require "rails_helper"

RSpec.describe CashRegisters::AutoOpenJob, type: :job do
  let(:shop) do
    create(:shop,
      auto_open_cash_register: true,
      auto_open_cash_register_time: Time.zone.parse("08:00"))
  end

  let(:schedule_config) { shop.create_shop_schedule_config }

  before do
    allow(Time).to receive(:current).and_return(
      Time.zone.parse("2026-02-28 08:00:00").in_time_zone("America/Sao_Paulo")
    )
  end

  describe "#perform" do
    context "when all conditions are met" do
      before do
        schedule_config.update!(saturday_active: true)
      end

      it "opens the cash register" do
        expect {
          described_class.new.perform(shop.id)
        }.to change { shop.cash_registers.count }.by(1)
      end

      it "re-schedules for the next day" do
        expect(described_class).to receive_message_chain(:set, :perform_later)
          .and_return(double(provider_job_id: "new-jid"))

        described_class.new.perform(shop.id)
      end
    end

    context "when cash register is already open" do
      before do
        schedule_config.update!(saturday_active: true)
        shop.cash_registers.create!
      end

      it "does not open another cash register" do
        expect {
          described_class.new.perform(shop.id)
        }.not_to change { shop.cash_registers.count }
      end
    end

    context "when day is inactive in schedule" do
      before do
        schedule_config.update!(saturday_active: false)
      end

      it "does not open the cash register" do
        expect {
          described_class.new.perform(shop.id)
        }.not_to change { shop.cash_registers.count }
      end
    end

    context "when feature is disabled" do
      before do
        shop.update!(auto_open_cash_register: false)
      end

      it "does not open the cash register" do
        expect {
          described_class.new.perform(shop.id)
        }.not_to change { shop.cash_registers.count }
      end

      it "does not re-schedule" do
        expect(described_class).not_to receive(:set)
        described_class.new.perform(shop.id)
      end
    end

    context "when shop does not exist" do
      it "does not raise an error" do
        expect { described_class.new.perform(0) }.not_to raise_error
      end
    end

    context "when shop has no schedule config" do
      before do
        shop.shop_schedule_config&.destroy
        shop.reload
      end

      it "considers the day as active and opens the register" do
        expect {
          described_class.new.perform(shop.id)
        }.to change { shop.cash_registers.count }.by(1)
      end
    end
  end
end
