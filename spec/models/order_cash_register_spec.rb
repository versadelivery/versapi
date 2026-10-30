require "rails_helper"

RSpec.describe Order, "cash register integration", type: :model do
  let(:shop) { create(:shop) }
  let!(:cash_register) { create(:cash_register, shop: shop) }

  describe "#handle_cash_register_transaction" do
    context "when order is paid with cash" do
      let(:order) { create(:order, shop: shop, payment_method: :cash, total_price: 50.0) }

      it "creates an order_cash transaction" do
        expect {
          order.update!(paid_at: Time.current)
        }.to change { cash_register.cash_register_transactions.count }.by(1)

        transaction = cash_register.cash_register_transactions.last
        expect(transaction.kind).to eq("order_cash")
        expect(transaction.amount).to eq(50.0)
        expect(transaction.description).to eq("Pagamento do pedido ##{order.id}")
      end
    end

    context "when order is paid with debit" do
      let(:order) { create(:order, shop: shop, payment_method: :debit, total_price: 75.0) }

      it "creates an order_debit transaction" do
        order.update!(paid_at: Time.current)

        transaction = cash_register.cash_register_transactions.last
        expect(transaction.kind).to eq("order_debit")
        expect(transaction.amount).to eq(75.0)
      end
    end

    context "when order is paid with credit" do
      let(:order) { create(:order, shop: shop, payment_method: :credit, total_price: 100.0) }

      it "creates an order_credit transaction" do
        order.update!(paid_at: Time.current)

        transaction = cash_register.cash_register_transactions.last
        expect(transaction.kind).to eq("order_credit")
        expect(transaction.amount).to eq(100.0)
      end
    end

    context "when order is paid with pix" do
      let(:order) { create(:order, shop: shop, payment_method: :manual_pix, total_price: 30.0) }

      it "creates an order_pix transaction" do
        order.update!(paid_at: Time.current)

        transaction = cash_register.cash_register_transactions.last
        expect(transaction.kind).to eq("order_pix")
        expect(transaction.amount).to eq(30.0)
      end
    end

    context "when order is cancelled" do
      let(:order) { create(:order, shop: shop, payment_method: :cash, total_price: 50.0) }

      it "does not touch the cash register when the order was never paid" do
        expect { order.update!(status: :cancelled) }.not_to change { CashRegisterTransaction.count }
      end
    end

    context "when no cash register is open" do
      let(:order) { create(:order, shop: shop, payment_method: :cash, total_price: 50.0) }

      before { cash_register.close_cash_register }

      it "does not create a transaction" do
        expect {
          order.update!(paid_at: Time.current)
        }.not_to change { CashRegisterTransaction.count }
      end
    end

    context "when order already has a transaction and is then cancelled" do
      let(:order) { create(:order, shop: shop, payment_method: :cash, total_price: 50.0) }

      it "keeps the payment entry and adds a cancellation exit of the same amount" do
        order.update!(paid_at: Time.current)

        expect { order.update!(status: :cancelled) }.to change { cash_register.cash_register_transactions.count }.by(1)

        expect(order.reload.cash_register_transaction.kind).to eq("order_cash")
        reversal = cash_register.cash_register_transactions.order(:id).last
        expect(reversal.kind).to eq("order_canceled")
        expect(reversal.amount).to eq(50.0)
        expect(reversal.description).to eq("Cancelamento do pedido ##{order.id}")
      end

      it "leaves the cash statement balance at zero" do
        order.update!(total_price: 957.24, paid_at: Time.current)
        order.update!(status: :cancelled)

        summary = Reports::Interactors::CalculateCashRegisterStatement
          .call(shop: shop, start_date: Date.current.to_s, end_date: Date.current.to_s).summary

        expect(summary).to include(total_entries: 957.24, total_exits: 957.24, balance: 0.0)
      end
    end
  end
end
