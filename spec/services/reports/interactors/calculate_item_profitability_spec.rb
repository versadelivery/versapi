require "rails_helper"

RSpec.describe Reports::Interactors::CalculateItemProfitability do
  let(:shop) { create(:shop) }
  let(:group) { create(:catalog_group, shop: shop, name: "Bebidas") }
  let(:catalog_item_with_cost) { create(:catalog_item, catalog_group: group, name: "Coca-Cola", cost: 3.0) }
  let(:catalog_item_no_cost) { create(:catalog_item, catalog_group: group, name: "Água", cost: nil) }

  describe "#call" do
    context "when shop has orders with items that have cost" do
      before do
        order = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
        create(:order_item, order: order, catalog_item: catalog_item_with_cost, name: "Coca-Cola", quantity: 5, price: 10.0, total_price: 50.0)
        create(:order_item, order: order, catalog_item: catalog_item_no_cost, name: "Água", quantity: 2, price: 5.0, total_price: 10.0)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns items with profitability data" do
        expect(service.items.length).to eq(2)
      end

      it "calculates profit correctly for items with cost" do
        coca = service.items.find { |i| i[:name] == "Coca-Cola" }
        expect(coca[:revenue]).to eq(50.0)
        expect(coca[:total_cost]).to eq(15.0)
        expect(coca[:profit]).to eq(35.0)
        expect(coca[:margin_percentage]).to eq(70.0)
      end

      it "returns nil margin for items without cost" do
        agua = service.items.find { |i| i[:name] == "Água" }
        expect(agua[:margin_percentage]).to be_nil
      end

      it "returns items sorted by profit DESC" do
        expect(service.items.first[:profit]).to be >= service.items.last[:profit]
      end

      it "returns summary with totals" do
        expect(service.summary[:total_revenue]).to eq(60.0)
        expect(service.summary[:total_cost]).to eq(15.0)
        expect(service.summary[:total_profit]).to eq(45.0)
        expect(service.summary[:items_without_cost]).to eq(1)
      end
    end

    context "when orders are cancelled" do
      before do
        order = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :cancelled)
        create(:order_item, order: order, catalog_item: catalog_item_with_cost, name: "Coca-Cola", quantity: 3, price: 10.0, total_price: 30.0)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "excludes cancelled order items" do
        expect(service.items).to be_empty
      end
    end

    context "when shop is nil" do
      subject(:service) do
        described_class.call(shop: nil, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when start_date is missing" do
      subject(:service) do
        described_class.call(shop: shop, start_date: nil, end_date: "2026-02-28")
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to include("início")
      end
    end
  end
end
