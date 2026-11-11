require "rails_helper"

RSpec.describe Orders::Interactors::RemoveItems do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group) }
  let(:order) { create(:order, shop: shop, total_items_price: 50.0, total_price: 50.0) }
  let!(:item1) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, total_price: 20.0) }
  let!(:item2) { create(:order_item, order: order, catalog_item: catalog_item, price: 30.0, total_price: 30.0) }

  describe "#call" do
    context "when no removed_item_ids are provided" do
      subject(:service) { described_class.call(order: order, params: {}) }

      it "succeeds without removing items" do
        expect(service.success?).to be true
        expect(order.order_items.count).to eq(2)
      end
    end

    context "when removing a valid item" do
      subject(:service) { described_class.call(order: order, params: { removed_item_ids: [ item1.id ] }) }

      it "removes the item" do
        expect { service }.to change { order.order_items.count }.by(-1)
        expect(service.success?).to be true
      end

      it "recalculates the order total" do
        service
        order.reload
        expect(order.total_items_price).to eq(30.0)
      end
    end

    context "when a pickup order has a percentage discount" do
      subject(:service) { described_class.call(order: order, params: { removed_item_ids: [ item1.id ] }) }

      let(:order) { create(:order, shop: shop, withdrawal: true, total_items_price: 50.0, pickup_adjustment_amount: -5.0, total_price: 45.0) }

      before do
        config = shop.shop_delivery_config || create(:shop_delivery_config, shop: shop)
        config.update!(pickup_adjustment_type: :discount, pickup_value_type: :percentage, pickup_adjustment_value: 10)
      end

      it "recalculates the discount with the same percentage" do
        service
        order.reload
        expect(order.pickup_adjustment_amount).to eq(-3.0)
        expect(order.total_price).to eq(27.0)
      end
    end

    context "when a pickup order has a fixed discount" do
      subject(:service) { described_class.call(order: order, params: { removed_item_ids: [ item1.id ] }) }

      let(:order) { create(:order, shop: shop, withdrawal: true, total_items_price: 50.0, pickup_adjustment_amount: -5.0, total_price: 45.0) }

      before do
        config = shop.shop_delivery_config || create(:shop_delivery_config, shop: shop)
        config.update!(pickup_adjustment_type: :discount, pickup_value_type: :fixed, pickup_adjustment_value: 5)
      end

      it "keeps the discount amount" do
        service
        order.reload
        expect(order.pickup_adjustment_amount).to eq(-5.0)
        expect(order.total_price).to eq(25.0)
      end
    end

    context "when trying to remove all items" do
      subject(:service) { described_class.call(order: order, params: { removed_item_ids: [ item1.id, item2.id ] }) }

      it "fails with an error about minimum items" do
        expect(service.success?).to be false
        expect(service.message).to include("pelo menos 1 item")
      end

      it "does not remove any items" do
        service
        expect(order.order_items.count).to eq(2)
      end
    end

    context "when removed_item_ids do not match any items" do
      subject(:service) { described_class.call(order: order, params: { removed_item_ids: [ 99999 ] }) }

      it "succeeds without removing anything" do
        expect(service.success?).to be true
        expect(order.order_items.count).to eq(2)
      end
    end
  end
end
