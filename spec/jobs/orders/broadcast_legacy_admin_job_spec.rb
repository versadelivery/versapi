require "rails_helper"

RSpec.describe Orders::BroadcastLegacyAdminJob, type: :job do
  let(:shop) { create(:shop) }

  # O cache de teste é :null_store (não guarda nada): troca por memória para exercitar o debounce
  around do |example|
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    example.run
    Rails.cache = original
  end

  describe ".enqueue_debounced" do
    it "schedules a single send for a burst of changes" do
      expect do
        3.times { described_class.enqueue_debounced(shop.id) }
      end.to have_enqueued_job(described_class).with(shop.id).once
    end

    it "schedules again for another shop" do
      other = create(:shop)

      expect do
        described_class.enqueue_debounced(shop.id)
        described_class.enqueue_debounced(other.id)
      end.to have_enqueued_job(described_class).exactly(2).times
    end

    it "schedules again after the window was released by the send" do
      described_class.enqueue_debounced(shop.id)
      described_class.new.perform(shop.id)

      expect { described_class.enqueue_debounced(shop.id) }.to have_enqueued_job(described_class).with(shop.id)
    end
  end

  describe "#perform" do
    before { allow(ActionCable.server).to receive(:broadcast) }

    it "sends the whole list of today's orders to the legacy stream as order_updated" do
      create_list(:order, 2, shop: shop)
      payload = nil
      allow(ActionCable.server).to receive(:broadcast) { |_channel, data| payload = data }

      described_class.new.perform(shop.id)

      expect(ActionCable.server).to have_received(:broadcast).with("order_admin_#{shop.id}", hash_including(event: "order_updated"))
      expect(payload[:data].serializable_hash[:data].size).to eq(2)
    end

    it "does not touch the v2 stream" do
      described_class.new.perform(shop.id)

      expect(ActionCable.server).not_to have_received(:broadcast).with("order_admin_v2_#{shop.id}", anything)
    end
  end
end
