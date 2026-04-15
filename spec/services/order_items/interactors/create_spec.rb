require "rails_helper"

RSpec.describe OrderItems::Interactors::Create do
  let(:shop) { create(:shop, approved: true) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, price: 20.0, price_with_discount: 15.0) }
  let(:order) { create(:order, shop: shop) }
  let(:item) { { catalog_item_id: catalog_item.id, quantity: 2, observation: "Sem sal" } }

  describe "#call" do
    subject(:service) { described_class.call(order: order, item: item, catalog_item: catalog_item) }

    it "succeeds" do
      expect(service.success?).to be true
    end

    it "creates an order item" do
      expect { service }.to change(OrderItem, :count).by(1)
    end

    it "sets the order item attributes correctly" do
      service
      order_item = service.order_item
      expect(order_item.name).to eq(catalog_item.name)
      expect(order_item.price).to eq(catalog_item.price)
      expect(order_item.price_with_discount).to eq(catalog_item.price_with_discount)
      expect(order_item.quantity).to eq(2)
      expect(order_item.observation).to eq("Sem sal")
      expect(order_item.order).to eq(order)
      expect(order_item.catalog_item).to eq(catalog_item)
    end

    it "returns the created order item" do
      expect(service.order_item).to be_a(OrderItem)
      expect(service.order_item).to be_persisted
    end

    context "with weight-based item" do
      let(:catalog_item) do
        create(:catalog_item, catalog_group: catalog_group, item_type: :weight_per_kg, price: 50.0,
               measure_interval: 0.1, min_weight: 0.1, max_weight: 10.0)
      end
      let(:item) { { catalog_item_id: catalog_item.id, weight: 0.5, quantity: nil } }

      it "creates a weight-based order item" do
        service
        order_item = service.order_item
        expect(order_item.item_type).to eq("weight_per_kg")
        expect(order_item.weight).to eq(0.5)
      end
    end
  end
end
