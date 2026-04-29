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

      it "creates an order_canceled transaction with correct description" do
        order.update!(status: :cancelled)

        transaction = cash_register.cash_register_transactions.last
        expect(transaction.kind).to eq("order_canceled")
        expect(transaction.description).to eq("Cancelamento do pedido ##{order.id}")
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

      it "updates the existing transaction" do
        order.update!(paid_at: Time.current)
        expect(order.reload.cash_register_transaction.kind).to eq("order_cash")

        order.update!(status: :cancelled)
        expect(order.reload.cash_register_transaction.kind).to eq("order_canceled")
        expect(order.cash_register_transaction.description).to eq("Cancelamento do pedido ##{order.id}")
      end
    end
  end
end
