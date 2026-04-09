require "rails_helper"

RSpec.describe Reports::Interactors::CalculateSalesByUser do
  let(:shop) { create(:shop) }
  let(:user1) { create(:user, shop: shop, name: "João") }
  let(:user2) { create(:user, shop: shop, name: "Maria") }

  describe "#call" do
    context "when shop has orders created by users" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered, created_by_user: user1)
        create(:order, shop: shop, total_price: 200.0, paid_at: "2026-02-15", status: :delivered, created_by_user: user1)
        create(:order, shop: shop, total_price: 150.0, paid_at: "2026-02-12", status: :delivered, created_by_user: user2)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns data grouped by user" do
        expect(service.data.length).to eq(2)
      end

      it "calculates revenue and order count correctly" do
        joao = service.data.find { |d| d[:user_name] == "João" }
        expect(joao[:order_count]).to eq(2)
        expect(joao[:revenue]).to eq(300.0)
        expect(joao[:average_ticket]).to eq(150.0)
      end

      it "returns data sorted by revenue DESC" do
        expect(service.data.first[:revenue]).to be >= service.data.last[:revenue]
      end

      it "returns summary" do
        expect(service.summary[:total_users]).to eq(2)
        expect(service.summary[:total_orders]).to eq(3)
        expect(service.summary[:total_revenue]).to eq(450.0)
      end
    end

    context "when orders have no created_by_user" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :delivered, created_by_user: nil)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "excludes orders without user" do
        expect(service.data).to be_empty
      end
    end

    context "when orders are cancelled" do
      before do
        create(:order, shop: shop, total_price: 100.0, paid_at: "2026-02-10", status: :cancelled, created_by_user: user1)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: "2026-02-01", end_date: "2026-02-28")
      end

      it "excludes cancelled orders" do
        expect(service.data).to be_empty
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
