require "rails_helper"

RSpec.describe Orders::Interactors::CalculateOrderTotal do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "with only total_items_price" do
      let(:order) { create(:order, shop: shop, total_items_price: 50.0, total_price: 0) }

      subject(:service) { described_class.call(order: order) }

      it "sets total_price to total_items_price" do
        service
        expect(order.reload.total_price).to eq(50.0)
      end
    end

    context "with delivery_fee" do
      let(:order) { create(:order, shop: shop, total_items_price: 50.0, delivery_fee: 10.0, total_price: 0) }

      subject(:service) { described_class.call(order: order) }

      it "adds delivery_fee to total" do
        service
        expect(order.reload.total_price).to eq(60.0)
      end
    end

    context "with zero delivery_fee" do
      let(:order) { create(:order, shop: shop, total_items_price: 50.0, delivery_fee: 0, total_price: 0) }

      subject(:service) { described_class.call(order: order) }

      it "does not add zero delivery fee" do
        service
        expect(order.reload.total_price).to eq(50.0)
      end
    end

    context "with discount_amount" do
      let(:order) { create(:order, shop: shop, total_items_price: 50.0, discount_amount: 5.0, total_price: 0) }

      subject(:service) { described_class.call(order: order) }

      it "subtracts discount from total" do
        service
        expect(order.reload.total_price).to eq(45.0)
      end
    end

    context "with payment_adjustment_amount (positive surcharge)" do
      let(:order) { create(:order, shop: shop, total_items_price: 50.0, payment_adjustment_amount: 3.0, total_price: 0) }

      subject(:service) { described_class.call(order: order) }

      it "adds payment adjustment to total" do
        service
        expect(order.reload.total_price).to eq(53.0)
      end
    end

    context "with payment_adjustment_amount (negative discount)" do
      let(:order) { create(:order, shop: shop, total_items_price: 50.0, payment_adjustment_amount: -5.0, total_price: 0) }

      subject(:service) { described_class.call(order: order) }

      it "subtracts payment discount from total" do
        service
        expect(order.reload.total_price).to eq(45.0)
      end
    end

    context "when total would be negative" do
      let(:order) { create(:order, shop: shop, total_items_price: 10.0, discount_amount: 50.0, total_price: 0) }

      subject(:service) { described_class.call(order: order) }

      it "clamps total to 0" do
        service
        expect(order.reload.total_price).to eq(0)
      end
    end

    context "with all components" do
      let(:order) do
        create(:order,
          shop: shop,
          total_items_price: 100.0,
          delivery_fee: 10.0,
          discount_amount: 5.0,
          payment_adjustment_amount: 3.0,
          total_price: 0
        )
      end

      subject(:service) { described_class.call(order: order) }

      it "calculates correct total" do
        service
        # 100 + 10 - 5 + 3 = 108
        expect(order.reload.total_price).to eq(108.0)
      end
    end
  end
end
