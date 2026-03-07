require "rails_helper"

RSpec.describe Order, type: :model do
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
        old_delivered = create(:order, shop: shop, status: :delivered, created_at: 2.days.ago)

        expect(Order.operational).not_to include(old_delivered)
      end

      it "excludes old cancelled orders" do
        old_cancelled = create(:order, shop: shop, status: :cancelled, created_at: 2.days.ago)

        expect(Order.operational).not_to include(old_cancelled)
      end
    end
  end
end
