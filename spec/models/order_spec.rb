require "rails_helper"

RSpec.describe Order, type: :model do
  describe "status transition validation" do
    let(:shop) { create(:shop) }

    context "when shop has order flow config" do
      before do
        create(:shop_order_flow_config, shop: shop, statuses: %w[received accepted in_preparation ready delivered])
      end

      it "allows valid forward transition" do
        order = create(:order, shop: shop, status: :received)
        order.status = :accepted
        expect(order).to be_valid
      end

      it "rejects skipping statuses" do
        order = create(:order, shop: shop, status: :received)
        order.status = :in_preparation
        expect(order).not_to be_valid
        expect(order.errors[:status]).to include(/transição inválida/)
      end

      it "rejects going backwards" do
        order = create(:order, shop: shop, status: :accepted)
        order.status = :received
        expect(order).not_to be_valid
        expect(order.errors[:status]).to include(/transição inválida/)
      end

      it "always allows cancellation" do
        order = create(:order, shop: shop, status: :received)
        order.update_column(:status, Order.statuses[:in_preparation])
        order.reload
        order.status = :cancelled
        expect(order).to be_valid
      end
    end

    context "when shop has no order flow config" do
      it "allows any transition (backwards compatible)" do
        order = create(:order, shop: shop, status: :received)
        order.status = :ready
        expect(order).to be_valid
      end
    end
  end

  describe "scopes" do
    let(:shop) { create(:shop) }

    describe ".from_today" do
      it "includes orders created after 2am today" do
        order = create(:order, shop: shop)
        expect(Order.from_today).to include(order)
      end

      it "excludes orders created before 2am yesterday" do
        order = create(:order, shop: shop, created_at: 2.days.ago)
        expect(Order.from_today).not_to include(order)
      end
    end

    describe ".in_progress" do
      it "includes orders that are not delivered or cancelled" do
        received = create(:order, shop: shop, status: :received)
        in_prep = create(:order, shop: shop, status: :in_preparation)
        ready = create(:order, shop: shop, status: :ready)

        result = Order.in_progress
        expect(result).to include(received, in_prep, ready)
      end

      it "excludes delivered and cancelled orders" do
        delivered = create(:order, shop: shop, status: :delivered)
        cancelled = create(:order, shop: shop, status: :cancelled)

        result = Order.in_progress
        expect(result).not_to include(delivered, cancelled)
      end
    end

    describe ".operational" do
      it "includes today's orders regardless of status" do
        delivered_today = create(:order, shop: shop, status: :delivered)
        cancelled_today = create(:order, shop: shop, status: :cancelled)

        result = Order.operational
        expect(result).to include(delivered_today, cancelled_today)
      end

      it "includes old orders still in progress" do
        old_in_prep = create(:order, shop: shop, status: :in_preparation, created_at: 2.days.ago)

        expect(Order.operational).to include(old_in_prep)
      end

      it "excludes old delivered orders" do
        old_delivered = create(:order, shop: shop, status: :delivered, created_at: 2.days.ago, updated_at: 2.days.ago)

        expect(Order.operational).not_to include(old_delivered)
      end

      it "excludes old cancelled orders" do
        old_cancelled = create(:order, shop: shop, status: :cancelled, created_at: 2.days.ago, updated_at: 2.days.ago)

        expect(Order.operational).not_to include(old_cancelled)
      end
    end
  end

  describe "validations" do
    let(:shop) { create(:shop, billing_delinquent: true) }

    it "prevents creating orders for delinquent shops" do
      order = build(:order, shop: shop)
      expect(order).not_to be_valid
      expect(order.errors[:base]).to include(/pendente/)
    end

    it "prevents withdrawal orders from getting 'left_for_delivery' status" do
      shop2 = create(:shop)
      order = create(:order, shop: shop2, withdrawal: true, status: :received)
      order.status = :left_for_delivery
      expect(order).not_to be_valid
      expect(order.errors[:status]).to include(/retirada/)
    end
  end

  describe "admin broadcast" do
    let!(:order) { create(:order) }

    before { allow(ActionCable.server).to receive(:broadcast) }

    it "sends only the changed order to the shop panel, once per transaction" do
      Order.transaction do
        order.update!(observation: "primeira")
        order.update!(observation: "segunda")
      end

      expect(ActionCable.server).to have_received(:broadcast)
        .with("order_admin_v2_#{order.shop_id}", hash_including(event: "order_upserted")).once
    end

    it "keeps old clients working with the full list, sent by a background job once per transaction" do
      expect do
        Order.transaction do
          order.update!(observation: "primeira")
          order.update!(observation: "segunda")
        end
      end.to have_enqueued_job(Orders::BroadcastLegacyAdminJob).with(order.shop_id).once

      # nada de lista inteira dentro da requisição
      expect(ActionCable.server).not_to have_received(:broadcast).with("order_admin_#{order.shop_id}", anything)
    end

    it "does not send the whole day's orders" do
      create(:order, shop: order.shop)
      payload = nil
      allow(ActionCable.server).to receive(:broadcast) { |channel, data| payload = data if channel.start_with?("order_admin_v2_") }

      order.update!(observation: "mudou")

      expect(payload[:data].serializable_hash[:data].size).to eq(1)
    end
  end

  describe "callbacks" do
    describe "#record_status_timestamps" do
      let(:shop) { create(:shop) }
      let(:order) { create(:order, shop: shop, status: :received) }

      it "sets accepted_at when status changes to accepted" do
        order.update_column(:status, Order.statuses[:received])
        order.reload
        order.update!(status: :accepted)
        expect(order.reload.accepted_at).to be_present
      end

      it "sets ready_at when status changes to ready" do
        order.update_columns(status: Order.statuses[:in_preparation])
        order.reload
        order.update!(status: :ready)
        expect(order.reload.ready_at).to be_present
      end

      it "generates review_token when status changes to delivered" do
        order.update_columns(status: Order.statuses[:in_preparation])
        order.reload
        order.update!(status: :delivered)
        expect(order.reload.review_token).to be_present
      end
    end
  end
end
