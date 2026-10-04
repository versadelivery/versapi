require "rails_helper"

RSpec.describe Orders::Organizers::Edit do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop, status: :received) }

  describe "#call" do
    context "when order is not found" do
      subject(:result) do
        described_class.call(
          order_id: 999999,
          params: {}
        )
      end

      it "fails" do
        expect(result.failure?).to be true
      end
    end

    context "when order is found and no items to modify" do
      subject(:result) do
        described_class.call(
          order_id: order.id,
          params: { status: "accepted" }
        )
      end

      it "succeeds" do
        expect(result.success?).to be true
      end

      it "updates the order" do
        result
        expect(order.reload.status).to eq("accepted")
      end
    end

    context "when editing items together with order fields" do
      let(:catalog_group) { create(:catalog_group, shop: shop) }
      let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0) }
      let!(:order_item) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, quantity: 1, total_price: 20.0) }

      subject(:result) do
        described_class.call(
          order_id: order.id,
          params: { items: [ { id: order_item.id, quantity: 3 } ], manual_adjustment: 5, total: 65.0 }
        )
      end

      it "succeeds and persists item and order changes" do
        expect(result.success?).to be true
        expect(order_item.reload.quantity).to eq(3)
        expect(order.reload.manual_adjustment).to eq(5)
        expect(order.total_price).to eq(65.0)
      end
    end

    context "when a later step fails after items were removed" do
      let(:catalog_group) { create(:catalog_group, shop: shop) }
      let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0) }
      let!(:item1) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, quantity: 1, total_price: 20.0) }
      let!(:item2) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, quantity: 1, total_price: 20.0) }

      subject(:result) do
        described_class.call(
          order_id: order.id,
          params: { removed_item_ids: [ item1.id ], new_items: [ { catalog_item_id: 0, quantity: 1 } ] }
        )
      end

      it "fails with a readable message and rolls back the removal" do
        expect(result.failure?).to be true
        expect(result.message).not_to include("Context")
        expect(result.message).to start_with("Erro ao adicionar")
        expect(order.order_items.reload.map(&:id)).to match_array([ item1.id, item2.id ])
      end
    end

    context "when removing every item" do
      let(:catalog_group) { create(:catalog_group, shop: shop) }
      let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0) }
      let!(:item1) { create(:order_item, order: order, catalog_item: catalog_item, price: 20.0, quantity: 1, total_price: 20.0) }

      it "fails with the exact minimum-items message" do
        result = described_class.call(order_id: order.id, params: { removed_item_ids: [ item1.id ] })
        expect(result.message).to eq("O pedido deve ter pelo menos 1 item")
      end
    end

    context "when shop_id is given and the order belongs to another shop" do
      subject(:result) do
        described_class.call(order_id: order.id, shop_id: create(:shop).id, params: { status: "accepted" })
      end

      it "fails and leaves the order untouched" do
        expect(result.failure?).to be true
        expect(order.reload.status).to eq("received")
      end
    end
  end
end
