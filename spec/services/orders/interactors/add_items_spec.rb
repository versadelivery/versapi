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

  describe "weight_confirmed on a new weighted line" do
    let(:kg_item) { create(:catalog_item, catalog_group: catalog_group, price: 69.9, price_with_discount: nil, item_type: :weight_per_kg) }

    def add(attributes)
      described_class.call(order: order, params: { new_items: [ { catalog_item_id: kg_item.id, quantity: 1 }.merge(attributes) ] })
    end

    it "stores the weight and the confirmed flag, and prices the line" do
      result = add(weight: 1.57, weight_confirmed: true)

      expect(result.success?).to be true
      line = order.order_items.reload.last
      expect(line).to have_attributes(weight: 1.57, weight_confirmed: true)
      expect(line.total_price).to eq(109.74)
    end

    it "keeps the line unconfirmed when the flag is not sent" do
      add(weight: 1.57)

      expect(order.order_items.reload.last.weight_confirmed).to be false
    end

    it "ignores the flag on a unit item or a line without weight" do
      unit = create(:catalog_item, catalog_group: catalog_group, price: 5.0, item_type: :unit)

      described_class.call(order: order, params: { new_items: [ { catalog_item_id: unit.id, quantity: 1, weight_confirmed: true } ] })
      add(weight_confirmed: true)

      expect(order.order_items.reload.map(&:weight_confirmed)).to eq([ false, false ])
    end

    it "reads the flag sent as a string" do
      add(weight: 1.57, weight_confirmed: "true")

      expect(order.order_items.reload.last.weight_confirmed).to be true
    end
  end
end
