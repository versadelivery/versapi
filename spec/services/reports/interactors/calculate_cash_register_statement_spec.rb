require "rails_helper"

RSpec.describe Reports::Interactors::CalculateCashRegisterStatement do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when shop has cash register transactions" do
      let(:cash_register) { create(:cash_register, shop: shop) }

      before do
        create(:cash_register_transaction, cash_register: cash_register, kind: :opening, amount: 100.0, description: "Abertura de caixa")
        create(:cash_register_transaction, cash_register: cash_register, kind: :order_cash, amount: 50.0, description: "Pagamento do pedido #1")
        create(:cash_register_transaction, cash_register: cash_register, kind: :order_pix, amount: 30.0, description: "Pagamento do pedido #2")
        create(:cash_register_transaction, cash_register: cash_register, kind: :draw_cash, amount: 20.0, description: "Sangria dinheiro")
        create(:cash_register_transaction, cash_register: cash_register, kind: :order_canceled, amount: 15.0, description: "Cancelamento do pedido #3")
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns all transactions" do
        expect(service.transactions.length).to eq(5)
      end

      it "classifies entries correctly" do
        entries = service.transactions.select { |t| t[:type] == "entry" }
        expect(entries.length).to eq(3)
      end

      it "classifies exits correctly" do
        exits = service.transactions.select { |t| t[:type] == "exit" }
        expect(exits.length).to eq(2)
      end

      it "includes kind labels" do
        opening = service.transactions.find { |t| t[:kind] == "opening" }
        expect(opening[:kind_label]).to eq("Abertura")
      end

      it "returns summary with total_entries" do
        expect(service.summary[:total_entries]).to eq(180.0)
      end

      it "returns summary with total_exits" do
        expect(service.summary[:total_exits]).to eq(35.0)
      end

      it "returns summary with balance" do
        expect(service.summary[:balance]).to eq(145.0)
      end

      it "returns summary with transaction_count" do
        expect(service.summary[:transaction_count]).to eq(5)
      end
    end

    context "when shop has no cash register transactions" do
      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "returns success" do
        expect(service.success?).to be true
      end

      it "returns empty transactions" do
        expect(service.transactions).to be_empty
      end

      it "returns zero summary" do
        expect(service.summary[:total_entries]).to eq(0.0)
        expect(service.summary[:total_exits]).to eq(0.0)
        expect(service.summary[:balance]).to eq(0.0)
        expect(service.summary[:transaction_count]).to eq(0)
      end
    end

    context "when transactions are from another shop" do
      let(:other_shop) { create(:shop) }
      let(:other_register) { create(:cash_register, shop: other_shop) }

      before do
        create(:cash_register_transaction, cash_register: other_register, kind: :order_cash, amount: 999.0)
      end

      subject(:service) do
        described_class.call(shop: shop, start_date: 1.month.ago.to_date.to_s, end_date: Date.current.to_s)
      end

      it "excludes transactions from other shops" do
        expect(service.transactions).to be_empty
      end
    end

    context "with missing params" do
      it "fails when shop is nil" do
        result = described_class.call(shop: nil, start_date: "2026-01-01", end_date: "2026-01-31")
        expect(result.success?).to be false
      end

      it "fails when start_date is blank" do
        result = described_class.call(shop: shop, start_date: "", end_date: "2026-01-31")
        expect(result.success?).to be false
      end

      it "fails when end_date is blank" do
        result = described_class.call(shop: shop, start_date: "2026-01-01", end_date: "")
        expect(result.success?).to be false
      end
    end
  end
end
