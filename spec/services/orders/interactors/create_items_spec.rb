require "rails_helper"

RSpec.describe Orders::Interactors::CreateItems do
  let(:shop) { create(:shop) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0) }
  let(:order) { create(:order, shop: shop) }

  describe "#call" do
    context "when items are created successfully" do
      let(:params) do
        {
          items: [
            { catalog_item_id: catalog_item.id, quantity: 2 }
          ]
        }
      end

      subject(:service) { described_class.call(order: order, shop: shop, params: params) }

      before do
        result = double(:result, success?: true, order_item: create(:order_item, order: order, catalog_item: catalog_item))
        allow(OrderItems::Organizers::Create).to receive(:call).and_return(result)
      end

      it "succeeds" do
        expect(service.success?).to be true
      end

      it "returns the created items" do
        expect(service.items).to be_an(Array)
        expect(service.items.length).to eq(1)
      end
    end

    context "when item creation fails" do
      let(:params) do
        {
          items: [
            { catalog_item_id: 99999, quantity: 1 }
          ]
        }
      end

      subject(:service) { described_class.call(order: order, shop: shop, params: params) }

      before do
        failed_result = double(:result, success?: false, error: "Item not found")
        allow(OrderItems::Organizers::Create).to receive(:call).and_return(failed_result)
      end

      it "fails with the item error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Item not found")
      end
    end

    context "when multiple items are provided" do
      let(:catalog_item2) { create(:catalog_item, catalog_group: catalog_group, price: 15.0) }

      let(:params) do
        {
          items: [
            { catalog_item_id: catalog_item.id, quantity: 1 },
            { catalog_item_id: catalog_item2.id, quantity: 2 }
          ]
        }
      end

      subject(:service) { described_class.call(order: order, shop: shop, params: params) }

      before do
        item1 = create(:order_item, order: order, catalog_item: catalog_item)
        item2 = create(:order_item, order: order, catalog_item: catalog_item2)
        result1 = double(:result, success?: true, order_item: item1)
        result2 = double(:result, success?: true, order_item: item2)
        allow(OrderItems::Organizers::Create).to receive(:call).and_return(result1, result2)
      end

      it "creates all items" do
        expect(service.success?).to be true
        expect(service.items.length).to eq(2)
      end
    end
  end
end
