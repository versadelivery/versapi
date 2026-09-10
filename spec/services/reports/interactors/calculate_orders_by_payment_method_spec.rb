require "rails_helper"

RSpec.describe Reports::Interactors::CalculateOrdersByPaymentMethod do
  let(:shop) { create(:shop) }
  let(:today) { Date.current.to_s }

  describe "#call" do
    subject(:result) { described_class.call(shop: shop, date: today) }

    context "when shop is nil" do
      subject(:result) { described_class.call(shop: nil, date: today) }

      it { expect(result.success?).to be false }
      it { expect(result.error).to include("obrigatório") }
    end

    context "when date is invalid" do
      subject(:result) { described_class.call(shop: shop, date: "not-a-date") }

      it { expect(result.success?).to be false }
      it { expect(result.error).to include("data inválido") }
    end

    context "when date is blank" do
      subject(:result) { described_class.call(shop: shop, date: nil) }

      it "defaults to today and returns success" do
        expect(result.success?).to be true
        expect(result.summary[:date]).to eq(Date.current.to_s)
      end
    end

    context "when there are no orders on the given date" do
      it { expect(result.success?).to be true }
      it { expect(result.data).to be_empty }
      it { expect(result.summary[:total_orders]).to eq(0) }
      it { expect(result.summary[:total_revenue]).to eq(0.0) }
    end

    context "when orders exist with different payment methods" do
      before do
        create(:order, shop: shop, payment_method: :cash,       total_price: 100.0, created_at: Time.current)
        create(:order, shop: shop, payment_method: :cash,       total_price: 50.0,  created_at: Time.current)
        create(:order, shop: shop, payment_method: :manual_pix, total_price: 200.0, created_at: Time.current)
        create(:order, shop: shop, payment_method: :credit,     total_price: 80.0,  created_at: Time.current)
      end

      it { expect(result.success?).to be true }

      it "groups orders by payment method" do
        expect(result.data.length).to eq(3)
      end

      it "uses correct labels" do
        labels = result.data.map { |g| g[:label] }
        expect(labels).to include("Dinheiro", "PIX", "Crédito")
      end

      it "uses correct colors" do
        cash_group = result.data.find { |g| g[:payment_method] == "cash" }
        expect(cash_group[:color]).to eq("#22c55e")
      end

      it "counts orders per group" do
        cash_group = result.data.find { |g| g[:payment_method] == "cash" }
        expect(cash_group[:order_count]).to eq(2)
      end

      it "sums revenue per group" do
        cash_group = result.data.find { |g| g[:payment_method] == "cash" }
        expect(cash_group[:total_revenue]).to eq(150.0)
      end

      it "sorts groups by total_revenue descending" do
        revenues = result.data.map { |g| g[:total_revenue] }
        expect(revenues).to eq(revenues.sort.reverse)
      end

      it "returns total_orders in summary" do
        expect(result.summary[:total_orders]).to eq(4)
      end

      it "returns total_revenue in summary" do
        expect(result.summary[:total_revenue]).to eq(430.0)
      end

      it "returns the date in summary" do
        expect(result.summary[:date]).to eq(today)
      end
    end

    context "when an order has no customer record" do
      before do
        create(:order, shop: shop, payment_method: :cash, total_price: 30.0,
               customer_name: "João PDV", created_at: Time.current)
      end

      it "uses customer_name as fallback" do
        order_entry = result.data.first[:orders].first
        expect(order_entry[:customer_name]).to eq("João PDV")
      end
    end

    context "when customer has no name and order has no customer_name" do
      before do
        create(:order, shop: shop, payment_method: :cash, total_price: 30.0,
               customer_name: nil, created_at: Time.current)
      end

      it "falls back to 'Cliente'" do
        order_entry = result.data.first[:orders].first
        expect(order_entry[:customer_name]).to eq("Cliente")
      end
    end

    context "when cancelled orders exist on the date" do
      before do
        create(:order, shop: shop, payment_method: :cash, total_price: 500.0,
               status: :cancelled, created_at: Time.current)
        create(:order, shop: shop, payment_method: :cash, total_price: 100.0,
               status: :delivered, created_at: Time.current)
      end

      it "excludes cancelled orders" do
        expect(result.summary[:total_orders]).to eq(1)
        expect(result.summary[:total_revenue]).to eq(100.0)
      end
    end

    context "when orders exist on a different date" do
      before do
        create(:order, shop: shop, payment_method: :cash, total_price: 100.0,
               created_at: 2.days.ago)
      end

      it "does not include orders from other dates" do
        expect(result.data).to be_empty
      end
    end

    context "when order belongs to a different shop" do
      let(:other_shop) { create(:shop) }

      before do
        create(:order, shop: other_shop, payment_method: :cash, total_price: 100.0,
               created_at: Time.current)
      end

      it "does not include orders from other shops" do
        expect(result.data).to be_empty
      end
    end

    context "order serialization" do
      let!(:order) do
        create(:order, shop: shop, payment_method: :debit, total_price: 75.0,
               status: :delivered, withdrawal: true, created_at: Time.current)
      end

      it "serializes all expected fields" do
        entry = result.data.first[:orders].first
        expect(entry[:id]).to eq(order.id)
        expect(entry[:total_price]).to eq(75.0)
        expect(entry[:status]).to eq("delivered")
        expect(entry[:status_label]).to eq("Entregue")
        expect(entry[:time_label]).to match(/\A\d{2}:\d{2}\z/)
        expect(entry[:withdrawal]).to be true
      end
    end

    context "when payment method is unknown (e.g. asaas_pix)" do
      before do
        create(:order, shop: shop, payment_method: :asaas_pix, total_price: 60.0,
               created_at: Time.current)
      end

      it "uses the defined label for asaas_pix" do
        group = result.data.find { |g| g[:payment_method] == "asaas_pix" }
        expect(group[:label]).to eq("PIX Online")
        expect(group[:color]).to eq("#0ea5e9")
      end
    end
  end
end
