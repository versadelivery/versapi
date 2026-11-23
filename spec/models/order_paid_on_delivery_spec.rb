require "rails_helper"

# Venda entregue tem que aparecer no extrato e nos relatórios (que filtram por paid_at), sem depender de alguém
# lembrar de marcar "pago". Vale para pedido do cliente (site) e do PDV (created_by_user).
RSpec.describe Order, "paid on delivery" do
  let(:shop) { create(:shop) }
  let(:staff) { create(:user, shop: shop) }

  def deliver(method, **attrs)
    order = create(:order, shop: shop, status: :ready, payment_method: method, paid_at: nil, total_price: 40.0, **attrs)
    order.update!(status: :delivered)
    order.reload
  end

  %w[cash debit credit manual_pix food_voucher].each do |method|
    it "marks a delivered #{method} order as paid (customer order)" do
      expect(deliver(method).paid_at).to be_within(1.minute).of(Time.current)
    end

    it "marks a delivered #{method} PDV order as paid" do
      expect(deliver(method, created_by_user_id: staff.id).paid_at).to be_present
    end
  end

  it "leaves fiado as a receivable (unpaid)" do
    expect(deliver("store_credit").paid_at).to be_nil
  end

  it "leaves automatic PIX to the payment webhook" do
    expect(deliver("asaas_pix").paid_at).to be_nil
  end

  it "does not auto-pay a table session order (paid when the session closes)" do
    session = create(:table_session, shop: shop)
    expect(deliver("cash", table_session_id: session.id).paid_at).to be_nil
  end

  it "keeps the paid_at that was already set" do
    paid = 2.hours.ago.change(usec: 0)
    order = create(:order, shop: shop, status: :ready, payment_method: "cash", paid_at: paid)
    order.update!(status: :delivered)

    expect(order.reload.paid_at).to eq(paid)
  end

  it "does not mark a cancelled order as paid" do
    order = create(:order, shop: shop, status: :ready, payment_method: "cash", paid_at: nil)
    order.update!(status: :cancelled)

    expect(order.reload.paid_at).to be_nil
  end

  it "does not mark as paid while the order is still in progress" do
    order = create(:order, shop: shop, status: :received, payment_method: "cash", paid_at: nil)
    order.update!(status: :accepted)

    expect(order.reload.paid_at).to be_nil
  end

  it "makes the delivered sale show up in the statement of the day" do
    order = deliver("cash")
    create(:order_item, order: order, quantity: 1, price: 40.0, total_price: 40.0)

    result = Reports::Interactors::CalculateStatement.call(shop: shop, date: Date.current.iso8601)

    expect(result.summary[:order_count]).to eq(1)
    expect(result.summary[:total_revenue]).to eq(40.0)
  end

  it "registers the cash entry when the cash register is open" do
    register = create(:cash_register, shop: shop, closed_at: nil)
    order = deliver("cash")

    expect(order.paid_at).to be_present
    expect(register.cash_register_transactions.order_cash.sum(:amount)).to eq(40.0)
  end
end
