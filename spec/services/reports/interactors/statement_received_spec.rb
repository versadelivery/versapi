require "rails_helper"

# Faturamento = pedidos entregues (pagos ou não); recebido = com baixa; a receber = sem baixa; cancelado fora
RSpec.describe Reports::Interactors::CalculateStatement, "received and receivable" do
  let(:shop) { create(:shop, approved: true) }

  def delivered(total:, paid:)
    order = create(:order, shop: shop, status: :delivered, payment_method: :cash, withdrawal: true, paid_at: (Time.current if paid))
    order.update_columns(total_price: total, total_items_price: total, delivery_fee: 0, delivered_at: Time.current)
    order
  end

  it "splits the delivered total into received and receivable, and drops cancelled" do
    delivered(total: 10, paid: true)
    delivered(total: 5, paid: false)
    create(:order, shop: shop, status: :cancelled, paid_at: nil).update_columns(total_price: 99)

    summary = described_class.call(shop: shop, date: Date.current.iso8601).summary

    expect(summary).to include(order_count: 2, total_revenue: 15.0, received_total: 10.0, receivable_total: 5.0)
  end

  it "keeps a delivered order in the day after its payment confirmation is undone" do
    order = delivered(total: 8, paid: true)
    order.update!(paid_at: nil)

    summary = described_class.call(shop: shop, date: Date.current.iso8601).summary

    expect(summary).to include(order_count: 1, receivable_total: 8.0, received_total: 0.0)
  end
end
