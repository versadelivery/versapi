require "rails_helper"

RSpec.describe Reports::Interactors::CalculateSalesByNeighborhood do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has orders with addresses" do
      before do
        order1 = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
        order2 = create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-12", status: :delivered)
        order3 = create(:order, shop: shop, total_price: 150.0, paid_at: "2026-02-15", status: :delivered)
        order4 = create(:order, shop: shop, total_price: 80.0, paid_at: "2026-02-18", status: :delivered)

        OrderAddress.create!(order: order1, neighborhood: "Centro", address: "Rua A")
        OrderAddress.create!(order: order2, neighborhood: "Centro", address: "Rua B")
        OrderAddress.create!(order: order3, neighborhood: "Jardins", address: "Rua C")
        OrderAddress.create!(order: order4, neighborhood: "Jardins", address: "Rua D")
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "groups by neighborhood" do
        expect(service.data.length).to eq(2)
      end

      it "calculates neighborhood totals correctly" do
        centro = service.data.find { |d| d[:neighborhood] == "Centro" }
        expect(centro[:orders]).to eq(2)
        expect(centro[:revenue]).to eq(300.0)
      end

      it "sorts by revenue DESC" do
        revenues = service.data.map { |d| d[:revenue] }
        expect(revenues).to eq(revenues.sort.reverse)
      end

      it "calculates average ticket per neighborhood" do
        centro = service.data.find { |d| d[:neighborhood] == "Centro" }
        expect(centro[:average_ticket]).to eq(150.0)
      end

      it "calculates percentages" do
        total_pct = service.data.sum { |d| d[:order_percentage] }
        expect(total_pct).to be_within(0.5).of(100.0)
      end

      it "returns summary" do
        expect(service.summary[:total_neighborhoods]).to eq(2)
        expect(service.summary[:top_neighborhood][:neighborhood]).to eq("Centro")
      end
    end

    context "when shop charges by neighborhood (text column empty)" do
      before do
        config = shop.shop_delivery_config || create(:shop_delivery_config, :per_neighborhood, shop: shop)
        area = ShopDeliveryNeighborhood.create!(shop_delivery_config: config, name: "Aldeota", amount: 5)
        2.times do |i|
          order = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-1#{i}", status: :delivered)
          OrderAddress.create!(order: order, neighborhood: nil, shop_delivery_neighborhood: area, address: "Rua X")
        end
      end

      it "groups by the registered neighborhood name" do
        service = described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
        expect(service.data.map { |d| [ d[:neighborhood], d[:orders] ] }).to eq([ [ "Aldeota", 2 ] ])
      end
    end

    context "when orders have no address" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns empty data" do
        expect(service.data).to be_empty
      end

      it "returns summary with zero neighborhoods" do
        expect(service.summary[:total_neighborhoods]).to eq(0)
      end
    end

    context "when cancelled orders are excluded" do
      before do
        order = create(:order, shop: shop, total_price: 500.0, paid_at: "2026-02-10", status: :cancelled)
        OrderAddress.create!(order: order, neighborhood: "Centro", address: "Rua A")

        order2 = create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered)
        OrderAddress.create!(order: order2, neighborhood: "Centro", address: "Rua B")
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "excludes cancelled orders" do
        centro = service.data.find { |d| d[:neighborhood] == "Centro" }
        expect(centro[:orders]).to eq(1)
        expect(centro[:revenue]).to eq(100.0)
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
