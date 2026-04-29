require "rails_helper"

RSpec.describe Reports::Interactors::CalculateWeeklySummary do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has orders in the current week" do
      let(:monday) { Date.current.beginning_of_week(:monday) }

      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: monday.beginning_of_day + 10.hours, status: :delivered)
        create(:order, shop: shop, total_price: 200.0, paid_at: monday.beginning_of_day + 14.hours, status: :delivered)
        create(:order, shop: shop, total_price: 150.0, paid_at: (monday + 1.day).beginning_of_day + 12.hours, status: :delivered)
      end

      subject(:service) { described_class.call(shop: shop) }

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns current week total revenue" do
        expect(service.current_week[:total_revenue]).to eq(450.0)
      end

      it "returns current week total orders" do
        expect(service.current_week[:total_orders]).to eq(3)
      end

      it "returns current week average ticket" do
        expect(service.current_week[:average_ticket]).to eq(150.0)
      end

      it "returns current week start and end dates" do
        expect(service.current_week[:start_date]).to eq(monday.to_s)
        expect(service.current_week[:end_date]).to eq(Date.current.to_s)
      end

      it "returns best day with highest revenue" do
        expect(service.current_week[:best_day]).not_to be_nil
        expect(service.current_week[:best_day][:revenue]).to eq(300.0)
        expect(service.current_week[:best_day][:date]).to eq(monday.to_s)
      end
    end

    context "when shop has orders in both weeks" do
      let(:monday) { Date.current.beginning_of_week(:monday) }
      let(:prev_monday) { monday - 7.days }

      before do
        # Current week
        create(:order, shop: shop, total_price: 200.0, paid_at: monday.beginning_of_day + 10.hours, status: :delivered)

        # Previous week
        create(:order, shop: shop, total_price: 100.0, paid_at: prev_monday.beginning_of_day + 10.hours, status: :delivered)
      end

      subject(:service) { described_class.call(shop: shop) }

      it "calculates revenue variation" do
        expect(service.comparison[:revenue_variation]).to eq(100.0)
      end

      it "calculates orders variation" do
        expect(service.comparison[:orders_variation]).to eq(0.0)
      end

      it "returns previous week data" do
        expect(service.previous_week[:total_revenue]).to eq(100.0)
        expect(service.previous_week[:total_orders]).to eq(1)
      end
    end

    context "when shop has no orders" do
      subject(:service) { described_class.call(shop: shop) }

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns zero values for current week" do
        expect(service.current_week[:total_revenue]).to eq(0.0)
        expect(service.current_week[:total_orders]).to eq(0)
        expect(service.current_week[:average_ticket]).to eq(0.0)
      end

      it "returns nil for best day and top product" do
        expect(service.current_week[:best_day]).to be_nil
        expect(service.current_week[:top_product]).to be_nil
      end

      it "returns nil for comparison when previous week is zero" do
        expect(service.comparison[:revenue_variation]).to be_nil
        expect(service.comparison[:orders_variation]).to be_nil
      end
    end

    context "when cancelled orders are excluded" do
      let(:monday) { Date.current.beginning_of_week(:monday) }

      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: monday.beginning_of_day + 10.hours, status: :delivered)
        create(:order, shop: shop, total_price: 500.0, paid_at: monday.beginning_of_day + 12.hours, status: :cancelled)
      end

      subject(:service) { described_class.call(shop: shop) }

      it "excludes cancelled orders from revenue" do
        expect(service.current_week[:total_revenue]).to eq(100.0)
      end

      it "excludes cancelled orders from count" do
        expect(service.current_week[:total_orders]).to eq(1)
      end
    end

    context "when shop has order items for top product" do
      let(:monday) { Date.current.beginning_of_week(:monday) }

      before do
        order1 = create(:order, shop: shop, total_price: 100.0, paid_at: monday.beginning_of_day + 10.hours, status: :delivered)
        order2 = create(:order, shop: shop, total_price: 100.0, paid_at: monday.beginning_of_day + 12.hours, status: :delivered)

        catalog_item = create(:catalog_item, catalog_group: create(:catalog_group, shop: shop))

        create(:order_item, order: order1, catalog_item: catalog_item, name: "Pizza Margherita", quantity: 3, total_price: 60.0)
        create(:order_item, order: order1, catalog_item: catalog_item, name: "Pizza Calabresa", quantity: 1, total_price: 40.0)
        create(:order_item, order: order2, catalog_item: catalog_item, name: "Pizza Margherita", quantity: 2, total_price: 40.0)
      end

      subject(:service) { described_class.call(shop: shop) }

      it "returns top product by quantity" do
        expect(service.current_week[:top_product]).not_to be_nil
        expect(service.current_week[:top_product][:name]).to eq("Pizza Margherita")
        expect(service.current_week[:top_product][:quantity]).to eq(5)
        expect(service.current_week[:top_product][:revenue]).to eq(100.0)
      end
    end

    context "when shop is nil" do
      subject(:service) { described_class.call(shop: nil) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to eq("Shop é obrigatório")
      end
    end
  end
end
