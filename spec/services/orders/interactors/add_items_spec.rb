require "rails_helper"

RSpec.describe Orders::Interactors::AddItems do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 15.0) }
  let(:order) { create(:order, shop: shop, total_items_price: 50.0, total_price: 50.0) }

  describe "#call" do
    context "when no new_items are provided" do
      subject(:service) { described_class.call(order: order, params: {}) }

      it "succeeds without adding items" do
        expect(service.success?).to be true
        expect(order.order_items.count).to eq(0)
      end
    end

    context "when new items are added successfully" do
      let(:item_data) do
        {
          catalog_item_id: catalog_item.id,
          quantity: 2,
          observation: nil
        }
      end
      let(:params) { { new_items: [ item_data ] } }

      before do
        result = double(success?: true)
        allow(OrderItems::Organizers::Create).to receive(:call).and_return(result)
        allow(order).to receive_message_chain(:order_items, :sum).and_return(30.0)
        allow(order).to receive(:reload).and_return(order)
        allow(order).to receive(:update!).and_return(true)
        allow(order).to receive(:delivery_fee).and_return(0)
        allow(order).to receive(:discount_amount).and_return(0)
        allow(order).to receive(:payment_adjustment_amount).and_return(0)
        allow(order).to receive(:manual_adjustment).and_return(0)
      end

      it "calls OrderItems::Organizers::Create for each new item" do
        expect(OrderItems::Organizers::Create).to receive(:call).with(
          order: order,
          item: item_data,
          shop: order.shop
        )
        described_class.call(order: order, params: params)
      end
    end

    context "when an item creation fails" do
      let(:item_data) { { catalog_item_id: catalog_item.id, quantity: 1 } }
      let(:params) { { new_items: [ item_data ] } }

      before do
        failed_result = double(success?: false, error: "Item error", message: nil)
        allow(OrderItems::Organizers::Create).to receive(:call).and_return(failed_result)
      end

      it "fails with an error message" do
        service = described_class.call(order: order, params: params)
        expect(service.success?).to be false
        expect(service.message).to include("Erro ao adicionar item")
      end
    end
  end
end
