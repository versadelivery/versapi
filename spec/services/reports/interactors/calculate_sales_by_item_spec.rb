require "rails_helper"

RSpec.describe Reports::Interactors::CalculateSalesByItem do
  let(:shop) { create(:shop) }
  let(:group1) { create(:catalog_group, shop: shop, name: "Bebidas") }
  let(:group2) { create(:catalog_group, shop: shop, name: "Lanches") }
  let(:catalog_item1) { create(:catalog_item, catalog_group: group1, name: "Coca-Cola") }
  let(:catalog_item2) { create(:catalog_item, catalog_group: group2, name: "X-Burger") }

  describe "#call" do
    context "when shop has orders with items" do
      before do
        order1 = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
        order2 = create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-15", status: :delivered)

        create(:order_item, order: order1, catalog_item: catalog_item1, name: "Coca-Cola", quantity: 3, price: 10.0, total_price: 30.0)
        create(:order_item, order: order1, catalog_item: catalog_item2, name: "X-Burger", quantity: 2, price: 25.0, total_price: 50.0)
        create(:order_item, order: order2, catalog_item: catalog_item1, name: "Coca-Cola", quantity: 5, price: 10.0, total_price: 50.0)
        create(:order_item, order: order2, catalog_item: catalog_item2, name: "X-Burger", quantity: 1, price: 25.0, total_price: 25.0)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns items grouped by name" do
        expect(service.items.length).to eq(2)
      end

      it "calculates item quantities correctly" do
        coca = service.items.find { |i| i[:name] == "Coca-Cola" }
        expect(coca[:quantity]).to eq(8)
        expect(coca[:revenue]).to eq(80.0)
      end

      it "returns items sorted by revenue DESC" do
        expect(service.items.first[:revenue]).to be >= service.items.last[:revenue]
      end

      it "calculates percentages" do
        total_pct = service.items.sum { |i| i[:percentage] }
        expect(total_pct).to be_within(0.5).of(100.0)
      end

      it "returns groups" do
        expect(service.groups.length).to eq(2)
      end

      it "calculates group revenue correctly" do
        bebidas = service.groups.find { |g| g[:name] == "Bebidas" }
        expect(bebidas[:revenue]).to eq(80.0)
      end
    end

    context "with assembly choices and extras" do
      before do
        order = create(:order, shop: shop, total_price: 60.0, paid_at: "2026-02-10", status: :delivered)
        pizza = create(:order_item, order: order, catalog_item: catalog_item2, name: "Pizzas 1 Sabor - Média", quantity: 2, price: 0.0, total_price: 60.0)
        OrderItemStep.create!(order_item: pizza, name: "Sabor", value: "Nata", price: 25.0)
        OrderItemExtra.create!(order_item: pizza, name: "Borda de chocolate", price: 5.0)
      end

      subject(:service) { described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28") }

      it "lists each choice as a sub item named with the parent's size" do
        nata = service.sub_items.find { |s| s[:name] == "Nata - Média" }
        expect(nata).to include(kind: "step", quantity: 2, revenue: 50.0)
      end

      it "lists extras as sub items" do
        borda = service.sub_items.find { |s| s[:name] == "Borda de chocolate - Média" }
        expect(borda).to include(kind: "extra", quantity: 2, revenue: 10.0)
      end

      it "keeps the parent item revenue untouched" do
        expect(service.items.first[:revenue]).to eq(60.0)
      end
    end

    context "when orders are cancelled" do
      before do
        order = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :cancelled)
        create(:order_item, order: order, catalog_item: catalog_item1, name: "Coca-Cola", quantity: 3, price: 10.0, total_price: 30.0)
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
